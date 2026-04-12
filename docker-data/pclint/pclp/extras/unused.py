#!/usr/bin/env python3
"""
Finds and reports unused and unneeded PC-lint Plus suppression options.

This program ingests PC-lint Plus Diagnostic Accounting data from one or more runs of
PC-lint Plus over a given project. It will analyze that data to determine which
suppression options were unused, overlapping, or redundant. The output format is a
default vim errorfmt which will contain:

<filename>:<line>:<column> <option text> <optional patterns>

Sometimes only part of a suppression is unused, for example `-etype(844,int*, UNUSED*)`,
in which case a set of unused patterns will be provided indicating that the other
patterns are used.

There are three output categories. Unused or Impotent options are options which
either never apply to or vote in any potential message emission. Overlapping
overriders are options, such as single line suppressions, that provide override
all other suppressions, but are duplicated for a given encounter. Those should
be rare. Redundant options are a set of options that can be removed
without affecting any message emission outcome. Note that there are many
possible sets of redundant options, and this program tries to find the largest.

If any options are chosen as redundant, or show up in any output category that
should be kept, there is a mechanism to indicate to this program that should be kept.
Any options specified in the suppression "freeze" will be considered used and useful,
while calculating redundant options they will not be considered as part of the set to
remove.

A common reason for suppression options to appear as "unused" is that they are only
useful for certain build targets or specific build configurations. Instead of having to
suppress these once it is assured that they are actually used in at least one build
target and configuration, this program allows you to process all of a project's build
configuration at once and only output options which are never used, or always redundant.

Requires Python 3.7+

Optional modules:
    - tqdm: When installed, displays a progress bar while the script runs.
    - ijson: When installed, loads from the json files iteratively which greatly reduces
      peak memory consumption, at the expense of slightly slower processing.
    - pyzstd: When installed, allows reading compressed Diagnostic Accounting files.

Environment Variables:
    PCLP_DISABLE_TQDM: When set, disables progress bars even if tqdm is installed.
    PCLP_DISABLE_IJSON: When set, disables ijson loading even if ijson is installed.
    PCLP_DISABLE_PYZSTD: When set, disables pyzstd import even if pyzstd is installed.
    PCLP_UNUSED_LOG_FILE: When set, enables output of logging data to the specified file.
"""

import argparse
import contextlib
import dataclasses
import functools
import itertools
import json
import logging
import multiprocessing
import os
import pathlib
import re
import shlex
import sys
import time
import typing
from abc import ABC, abstractmethod
from collections import defaultdict
from typing import (
    Any,
    Callable,
    Dict,
    Generator,
    Generic,
    Iterable,
    List,
    NewType,
    Optional,
    Set,
    Tuple,
    Type,
    TypeVar,
    Union,
)

###
# Optional Imports
###

PROGRESS_BAR = False
if "PCLP_DISABLE_TQDM" not in os.environ:
    with contextlib.suppress(ImportError):
        import tqdm

        PROGRESS_BAR = True

ITERATIVE_JSON = False
if "PCLP_DISABLE_IJSON" not in os.environ:
    with contextlib.suppress(ImportError):
        import ijson

        ITERATIVE_JSON = True

ZSTD = False
if "PCLP_DISABLE_PYZSTD" not in os.environ:
    with contextlib.suppress(ImportError):
        import pyzstd

        ZSTD = True

RESOURCE = False
with contextlib.suppress(ImportError):
    import resource

    RESOURCE = True

if "PCLP_UNUSED_LOG_FILE" in os.environ:
    logging.basicConfig(
        filename=os.environ["PCLP_UNUSED_LOG_FILE"], level=logging.DEBUG
    )
else:
    logging.disable(logging.CRITICAL)

###
# Utilities
###

T = TypeVar("T")


def function_chain(funcs: Iterable[Callable]) -> Callable:
    """
    Creates a function which applies 'funcs' in a chain.

    The returned function will expect the first 'funcs' arguments as input. Each
    subsequent function will take the return value of the previous function as input.
    """
    return functools.partial(functools.reduce, lambda v, f: f(v), funcs)


def drop_keys(dictionary: Dict[T, Any], keys: Set[T]) -> None:
    """Drops 'keys' from 'dictionary'."""
    for key in keys:
        if key in dictionary:
            del dictionary[key]


# There is currently no way to type annotate a dataclass
def dataclass_fields(dataclass: Any) -> Set[str]:
    """Gets field names of dataclass."""
    return {f.name for f in dataclasses.fields(dataclass)}


# 'end' cannot have a type hint since multiprocessing.Event is a function and different
# versions of Python define the actual class elsewhere.
def spin(end, msg: str) -> None:
    """Creates a spinner that ends when 'end' is set."""
    with tqdm.tqdm(
        bar_format="{desc}: {elapsed} sec",
        desc=msg,
        leave=False,
        position=WORKER_NUM,  # Unique position for this worker's bar
    ) as t:
        while not end.is_set():
            time.sleep(1)
            t.update()


@contextlib.contextmanager
def long_process(msg: str):
    """Runs a long process displaying 'msg' if progress bars are enabled."""
    # Only display on root process, don't spawn another process on a child process just
    # to spin, there should be a spinner on the root process while the children work.
    if PROGRESS_BAR and WORKER_NUM == 0:
        # Use a separate process to run the spinner because the Python GIL is locked
        # during processes like "read()" and other long running processes, therefore a
        # separate thread wouldn't be able to update the spinner.
        @contextlib.contextmanager
        def multiproccess_spinner(msg: str):
            end = multiprocessing.Event()
            proc = multiprocessing.Process(target=spin, args=(end, msg))
            proc.start()

            try:
                yield
            finally:
                end.set()
                proc.join()

        with multiproccess_spinner(msg):
            yield
    else:
        yield


###
# Diagnostic Accounting
###

OptionID = NewType("OptionID", int)
OrbitID = NewType("OrbitID", int)
ModuleID = NewType("ModuleID", int)
DiagnosticID = NewType("DiagnosticID", int)
SuppressionID = NewType("SuppressionID", int)


class DiagAcc:
    """Base class for Diagnostic Accounting types."""


D = TypeVar("D", bound=DiagAcc)


@dataclasses.dataclass
class Diagnostic(DiagAcc):
    """Represents a potentially emitted message."""

    @dataclasses.dataclass
    class Highlight:
        """Represents a source range that is of interest to the diagnostic"""

        filename_start: str
        line_num_start: int
        col_num_start: int
        filename_end: str
        line_num_end: int
        col_num_end: int

    def __post_init__(self):
        """Converts highlights from a possible dict into Highlight dataclass."""
        if self.highlights is not None and isinstance(self.highlights, dict):
            self.highlights = [self.Highlight(**h) for h in self.highlights]

    uid: DiagnosticID
    module_id: ModuleID
    pass_num: int
    is_supplemental: bool
    parent_id: DiagnosticID
    supplemental_index: int
    msg_num: int
    filename: str
    full_filename: pathlib.PurePath
    line_num: int
    col_num: int
    is_fatal: bool
    is_suppressible: bool
    is_library: bool
    from_query: bool
    was_rejected: bool
    was_emitted: bool
    msg_text: str
    append_text: str
    highlights: Optional[List[Highlight]] = None


@dataclasses.dataclass
class Option(DiagAcc):
    """Represents an PC-lint Plus config option encountered on a given pass."""

    uid: OptionID
    module_id: ModuleID
    pass_num: int
    option_text: str
    filename: str
    full_filename: pathlib.PurePath
    line_num: int
    col_num: int

    def __str__(self) -> str:
        """Presents this option in the vim quickfix format"""
        return f"{self.filename}:{self.line_num}:{self.col_num}: {self.option_text}"


@dataclasses.dataclass
class Orbit(DiagAcc):
    """Represents a suppression applied to a diagnostic encounter."""

    uid: OrbitID
    diag_id: DiagnosticID
    supp_id: SuppressionID
    votes: int
    overrider: bool


@dataclasses.dataclass
class Suppression(DiagAcc):
    """Represents the effect of an option."""

    uid: SuppressionID
    option_id: OptionID
    effective_msg_set: str
    param_pattern: str
    is_enable: bool
    is_library: bool
    is_dss: bool


@dataclasses.dataclass
class Metadata(DiagAcc):
    """Contains metadata from the project run."""

    messages_output_file: str
    options_output_file: str
    suppressions_output_file: str
    orbits_output_file: str
    modules_output_file: str
    metadata_output_file: str
    diag_queue_size: int
    filter_null_orbits: bool
    exclude_library: bool
    exclude_suppressed_library: bool
    suppressions_processed: int
    options_processed: int
    orbits_processed: int
    diagnostics_processed: int
    modules_processed: int
    suppressions_written: int
    options_written: int
    orbits_written: int
    diagnostics_written: int
    modules_written: int


###
# File IO
###


@contextlib.contextmanager
def open_possibly_compressed(file: pathlib.Path):
    """Returns a file-like object to read from 'file' that might be compressed."""
    if file.suffix == ".zst":
        if ZSTD:
            with pyzstd.open(file, mode="rb") as f:
                yield f
        else:
            raise RuntimeError(
                "The pyzstd library must be available if using compressed files. If "
                f"{file} is not a zstandard compressed file please rename the extension."
            )
    else:
        # ijson performs its own buffering and json loads the whole file, so no
        # buffering is needed
        with open(file, mode="rb", buffering=0) as f:
            yield f


def load_json_from_file(
    file: pathlib.Path,
    obj_hook: Callable[[Dict[str, Any]], Any],
    steps: int,
    task_counter: str,
    unit: str,
) -> Iterable[Any]:
    """
    Returns dict representing data from JSON file 'file' using 'obj_hook'.

    steps: number of times obj_hook is expected to be invoked.
    task_counter: text to display representing which task this is
    unit: text to display what is being loaded from the file
    """
    with open_possibly_compressed(file) as f:
        if not ITERATIVE_JSON:
            with long_process(f"Reading {file} {task_counter}"):
                buf: str = f.read().decode("utf-8", "surrogatepass")

        # Perform this after read the file since the progress bars will overlap otherwise
        if PROGRESS_BAR:
            t = tqdm.tqdm(
                unit=unit,
                desc=f"Loading from {file} ({task_counter})",
                total=steps,
                leave=False,
                position=WORKER_NUM,
            )

            def update(arg: T) -> T:
                t.update()
                return arg

            obj_hook = function_chain([obj_hook, update])

        try:
            if ITERATIVE_JSON:
                items = ijson.items(f, "item")
                return list(filter(None, map(obj_hook, items)))

            return json.loads(buf, object_hook=obj_hook)
        except ProbableMisconfig as e:
            e.file = file
            raise e


###
# Data Import
###


class ProbableMisconfig(Exception):
    """An exception object indicate that the user may have passed the wrong file order."""

    def __init__(self, expected_type: Type[D], file: Optional[pathlib.Path] = None):
        self.expected = expected_type
        self.file = file

    def __str__(self) -> str:
        """Presents a user friendly message for this error."""
        return (
            "It is possible the wrong file order was passed. This function was "
            f"expected to load {self.expected.__name__} from the '{self.file or ''}'"
            "file. If this is not correct the file order may be incorrect.\n"
        )


def get_dataclass_obj_hook(
    cls: Type[D], is_windows_path: bool
) -> Callable[[Dict[str, Any]], Union[D, Dict[str, Any]]]:
    """Returns an object_hook function for JSON decoding a Diagnostic Accounting 'cls'."""
    resolved = typing.get_type_hints(cls)
    for key, hint in resolved.items():
        if typing.get_origin(hint) is not None:
            resolved[key] = lambda x: x
        if hint == pathlib.PurePath:
            resolved[key] = (
                pathlib.PureWindowsPath if is_windows_path else pathlib.PurePosixPath
            )

    def object_hook(obj: Dict[str, Any]) -> Union[D, Dict[str, Any]]:
        # This isn't a Diagnostic Accounting object, so just return as is
        if "id" not in obj:
            return obj
        # Avoid built-in 'id' function name
        obj["uid"] = obj.pop("id")
        try:
            obj = {k: resolved[k](v) for k, v in obj.items()}
        except KeyError as e:
            raise ProbableMisconfig(cls) from e
        return cls(**obj)

    return object_hook


class JSONTableLoader(ABC, Generic[D]):
    """Class capable of loading JSON information into itself."""

    @property
    @abstractmethod
    def obj_type(self) -> Type[D]:
        """DiagAcc object type this table is loading."""

    @abstractmethod
    def collector(self, obj: D) -> None:
        """Returns a method which given its obj_type, collects into itself."""

    def unwanted_keys(self) -> Set[str]:
        """Keys that can be removed from the object."""
        return set()

    def from_json_file(
        self,
        file: pathlib.Path,
        total_steps: int,
        task_cnt: str,
        is_windows: bool,
        unit: str,
    ) -> None:
        """Returns this class filled out with orbit info."""
        chain_fns: List[Callable] = [
            get_dataclass_obj_hook(self.obj_type, is_windows),
            self.collector,
        ]
        unwanted_keys = self.unwanted_keys()
        if unwanted_keys:

            def discard_unwanted(dictionary: Dict[str, Any]) -> Dict[str, Any]:
                """Drops unwanted keys from 'dictionary'."""
                for key in unwanted_keys:
                    if key in dictionary:
                        del dictionary[key]
                return dictionary

            chain_fns.insert(0, discard_unwanted)

        # Intentionally discard result
        load_json_from_file(
            file, function_chain(chain_fns), total_steps, task_cnt, unit
        )


@dataclasses.dataclass
class SlimDiagnostic(DiagAcc):
    """Represents a potentially emitted message. But only the parts we need"""

    uid: DiagnosticID
    is_suppressible: bool
    was_emitted: bool


class DiagnosticTableInfo(JSONTableLoader[SlimDiagnostic]):
    """Collection of Information needed from the orbit table."""

    def __init__(self) -> None:
        self.unsuppressible: Set[DiagnosticID] = set()
        self.emitted: Set[DiagnosticID] = set()
        self.collected = False

    def unwanted_keys(self) -> Set[str]:
        """Keys that can be removed from the object."""
        return dataclass_fields(Diagnostic) - dataclass_fields(SlimDiagnostic)

    @property
    def obj_type(self) -> Type[SlimDiagnostic]:
        """Returns that this table loads objects of Diagnostic type."""
        return SlimDiagnostic

    def collector(self, obj: Union[SlimDiagnostic, Dict[str, Any]]) -> None:
        """Returns object hook function for returning dating into this class."""
        if not isinstance(obj, SlimDiagnostic):
            return
        if obj.was_emitted:
            self.emitted.add(obj.uid)
        if not obj.is_suppressible:
            self.unsuppressible.add(obj.uid)

    def from_json_file(
        self,
        file: pathlib.Path,
        total_steps: int,
        task_cnt: str,
        is_windows: bool,
        unit: str,
    ) -> None:
        """Returns this class filled out with orbit info."""
        super().from_json_file(file, total_steps, task_cnt, is_windows, unit)
        self.collected = True


class DiagnosticEncounter(ABC):
    """Class to contain voting information meant for a single diagnostic."""

    @abstractmethod
    def add_vote(self, votes: int, suppr: SuppressionID) -> None:
        """Adds votes to encounter."""

    @abstractmethod
    def add_overrider(self, suppr: SuppressionID) -> bool:
        """Adds overrider to encounter. Returns False if it can't."""

    @abstractmethod
    def all_effective_voters(self) -> Set[SuppressionID]:
        """Returns all significant SuppressionIDs that appear in this encounter."""

    @abstractmethod
    def __hash__(self) -> int:
        """Returns hash of this classes' values."""

    @abstractmethod
    def __eq__(self, other) -> bool:
        """Returns if equal to other."""

    @abstractmethod
    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""

    @abstractmethod
    def diagnostic_enabled(self) -> bool:
        """Returns whether the diagnostic is enabled or not."""

    @abstractmethod
    def could_remove(self, suppr: SuppressionID) -> bool:
        """Returns whether the diagnostic outcome would remain if 'suppr' was removed."""

    @abstractmethod
    def do_remove(self, suppr: SuppressionID) -> None:
        """Remove 'suppr' from this encounter if present."""

    @abstractmethod
    def get_useful_votes(self) -> Dict[SuppressionID, int]:
        """Returns how much each suppression contributes to the outcome."""


E = TypeVar("E", bound=DiagnosticEncounter)


class EncounterOverriders(DiagnosticEncounter):
    """Class to contain overrider information meant for a single diagnostic."""

    def __init__(self, first: SuppressionID) -> None:
        self.overriders: Set[SuppressionID] = {first}

    def add_vote(self, *_) -> None:
        """Doesn't collect any votes."""

    def add_overrider(self, suppr: SuppressionID) -> bool:
        """Adds overrider to encounter."""
        self.overriders.add(suppr)
        return True

    def all_effective_voters(self) -> Set[SuppressionID]:
        """Returns all significant SuppressionIDs that vote in this encounter."""
        return self.overriders

    def __hash__(self) -> int:
        """Returns hash of this classes' values."""
        return hash(frozenset(self.overriders))

    def __eq__(self, other) -> bool:
        """Returns if equal to other."""
        if isinstance(other, EncounterOverriders):
            return self.overriders == other.overriders
        return NotImplemented

    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""
        return f"Overriders: {self.overriders}"

    def diagnostic_enabled(self) -> bool:
        """Returns whether the diagnostic is enabled or not."""
        return False

    def could_remove(self, suppr: SuppressionID) -> bool:
        """Returns whether the diagnostic outcome would remain if 'suppr' was removed."""
        return bool(self.overriders - {suppr})

    def do_remove(self, suppr: SuppressionID) -> None:
        """Remove 'suppr' from this encounter if present."""
        self.overriders.discard(suppr)

    def get_useful_votes(self) -> Dict[SuppressionID, int]:
        """Returns how much each suppression contributes to the outcome."""
        return {o: 1 for o in self.overriders}


class EncounterVotes(DiagnosticEncounter):
    """Class to contain voting information meant for a single diagnostic."""

    def __init__(self) -> None:
        self.votes: Dict[SuppressionID, int] = {}

    def add_vote(self, votes: int, suppr: SuppressionID) -> None:
        """Adds votes to encounter."""
        assert suppr not in self.votes, (
            "This suppression shouldn't have voted twice for the same diagnostic"
        )
        self.votes[suppr] = votes

    def add_overrider(self, suppr: SuppressionID) -> bool:
        """Cannot add overrider."""
        return False

    def all_effective_voters(self) -> Set[SuppressionID]:
        """Returns all significant SuppressionIDs that vote in this encounter."""
        return set(self.votes.keys())

    def __hash__(self) -> int:
        """Returns hash of this classes' values."""
        return hash(frozenset(self.votes.items()))

    def __eq__(self, other) -> bool:
        """Returns if equal to other."""
        if isinstance(other, EncounterVotes):
            return self.votes == other.votes
        return NotImplemented

    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""
        return f"Votes: {self.votes}"

    def _get_vote_count(self) -> int:
        return sum(self.votes.values())

    def diagnostic_enabled(self) -> bool:
        """Returns whether the diagnostic is enabled or not."""
        return self._get_vote_count() > 0

    def could_remove(self, suppr: SuppressionID) -> bool:
        """Returns whether the diagnostic outcome would remain if 'suppr' was removed."""
        if suppr not in self.votes:
            return True
        tested_outcome: bool = (self._get_vote_count() - self.votes[suppr]) > 0
        return self.diagnostic_enabled() == tested_outcome

    def do_remove(self, suppr: SuppressionID) -> None:
        """Remove 'suppr' from this encounter if present."""
        self.votes.pop(suppr, 0)

    def get_useful_votes(self) -> Dict[SuppressionID, int]:
        """Returns how much each suppression contributes to the outcome."""
        usefulness: defaultdict[SuppressionID, int] = defaultdict(int)
        emit_factor = 1 if self.diagnostic_enabled() else -1
        for suppr, val in self.votes.items():
            usefulness[suppr] += emit_factor * val
        return dict(usefulness)


class OrbitTableInfo(JSONTableLoader[Orbit]):
    """Base collection of Information needed from the orbit table."""

    def __init__(self, suppr_map: Dict[SuppressionID, SuppressionID]) -> None:
        self.voting_suppr: Set[SuppressionID] = set()
        # Only contains id not in the voting_suppr, as those are always used
        self.used_suppr: Set[SuppressionID] = set()
        self.suppr_map = suppr_map

    @property
    def obj_type(self) -> Type[Orbit]:
        """Returns that this table loads objects of Orbit type."""
        return Orbit

    def collector(self, obj: Orbit) -> None:
        """Returns object hook function for returning dating into this class."""
        obj.supp_id = self.suppr_map.get(obj.supp_id, obj.supp_id)
        if obj.supp_id not in self.voting_suppr:
            self.used_suppr.add(obj.supp_id)
            if obj.votes != 0:
                self.voting_suppr.add(obj.supp_id)
                self.used_suppr.discard(obj.supp_id)

    def get_useful_suppressions(
        self, supprs: Iterable[Suppression]
    ) -> Set[SuppressionID]:
        """
        Return IDs of suppressions that affect any orbit.

        Impotent suppressions do not affect the default suppression set, nor cast a
        non-zero vote in any orbit and are not useful.
        """
        default_suppr_ids = {s.uid for s in supprs if s.is_dss}
        return self.voting_suppr | (default_suppr_ids & self.used_suppr)

    def get_relevant_voting_information(
        self, diag_info: DiagnosticTableInfo
    ) -> Set[DiagnosticEncounter]:
        """Retrieves relevant voting information."""
        # No voting information was collected
        return set()

    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""
        return f"Voters: {self.voting_suppr}, Used: {self.used_suppr}"


class VoteCollectingOrbitTableInfo(OrbitTableInfo):
    """Collection of Information needed from the orbit table."""

    def __init__(self, *args) -> None:
        super().__init__(*args)
        self.diag_votes: defaultdict[DiagnosticID, DiagnosticEncounter] = defaultdict(
            EncounterVotes
        )

    def collector(self, obj: Orbit) -> None:
        """Returns object hook function for returning dating into this class."""
        super().collector(obj)
        if obj.votes != 0:
            if obj.overrider:
                if not self.diag_votes[obj.diag_id].add_overrider(obj.supp_id):
                    self.diag_votes[obj.diag_id] = EncounterOverriders(obj.supp_id)
            else:
                self.diag_votes[obj.diag_id].add_vote(obj.votes, obj.supp_id)

    def get_relevant_voting_information(
        self, diag_info: DiagnosticTableInfo
    ) -> Set[DiagnosticEncounter]:
        """Retrieves relevant voting information."""
        # Only do so if we actually collected information from the diagnostics file.
        if diag_info.collected:
            # All votes against an unsuppressible message are meaningless. Discard the
            # voting information. In the future PCLP-5188 will emit 686 for those.
            drop_keys(self.diag_votes, diag_info.unsuppressible)

            # Do a sanity check to ensure our assumed outcomes matches the "real" outcome.
            for uid, value in self.diag_votes.items():
                if (uid in diag_info.emitted) != value.diagnostic_enabled():
                    logging.warn(
                        f"Emit mismatch at {uid}. Expected: {value.diagnostic_enabled()}"
                    )
        return set(self.diag_votes.values())

    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""
        return f"Vote Table: {self.diag_votes} {super().__repr__()}"


@dataclasses.dataclass
class LoadedFileInformation:
    """Contains info loaded from the Diagnostic Accounting data of one run."""

    options: Iterable[Option]
    suppressions: Iterable[Suppression]
    diag_info: DiagnosticTableInfo
    orbit_info: OrbitTableInfo
    frozen_supprs: Set[SuppressionID]


@dataclasses.dataclass
class Config:
    """Contains information about a specific run to process."""

    options: pathlib.Path
    messages: pathlib.Path
    suppressions: pathlib.Path
    orbits: pathlib.Path
    metadata: pathlib.Path
    project_dir: pathlib.PurePath
    is_windows: bool
    report_unused_default_enables: bool
    process_diagnostics_file: bool
    only_unused_and_impotent: bool
    frozen: List[List[str]]

    def __post_init__(self):
        """Adjusts and asserts proper configuration."""
        self.project_dir = (
            pathlib.PureWindowsPath if self.is_windows else pathlib.PurePosixPath
        )(self.project_dir)
        assert self.project_dir.is_absolute(), (
            "Expected project directory to be an absolute path"
        )


def deduplicate_options(
    options: Iterable[Option], supprs: Optional[List[Suppression]] = None
) -> Tuple[List[Option], Dict[OptionID, OptionID], Dict[SuppressionID, SuppressionID]]:
    """
    Return options with duplicates removed and returned as set of ids.

    An option can be "duplicated" if it exists in a header file included in multiple
    modules, or if it exists in multiple passes. Either of these situation should be
    validated to ensure we are looking at the same exact "source" option before
    proceeding. Uniqueness is determined using the location information and option text.

    The second return value in the tuple will be the ids of the eliminated options
    mapping to the option ids they duplicated.

    Additionally this will deduplicate the suppressions listed as well based on the
    'supprs' field if provided.  A suppression is considered duplicated, if it was
    generated from a duplicated option. The option id fields of the resulting
    suppressions will be substituted for the non-duplicated option ids. If 'supprs' is
    provided, then this function will also populate the third return value with the ids
    of the eliminated suppressions mapping the suppression ids they duplicated.
    """
    if supprs is None:
        supprs = []
    options = list(options)

    suppr_key_t = Tuple[bool, bool, bool, str, str]

    def suppr_key(suppr: Suppression) -> suppr_key_t:
        return (
            suppr.is_enable,
            suppr.is_library,
            suppr.is_dss,
            suppr.effective_msg_set,
            suppr.param_pattern,
        )

    duplicate_ids: Dict[OptionID, OptionID] = {}
    duplicate_suppr_map: Dict[SuppressionID, SuppressionID] = {}

    parent_map: Dict[OptionID, List[Suppression]] = {o.uid: [] for o in options}
    for suppr in supprs:
        parent_map[suppr.option_id].append(suppr)
    parent_map = {k: sorted(v, key=suppr_key) for k, v in parent_map.items()}

    def option_key(opt: Option) -> Tuple[int, int, str, str, List[suppr_key_t]]:
        return (
            opt.line_num,
            opt.col_num,
            opt.option_text,
            opt.full_filename.as_posix(),
            [suppr_key(s) for s in parent_map[opt.uid]],
        )

    options = sorted(options, key=option_key)
    prev_unique: Option = Option(
        OptionID(-1), ModuleID(-1), -1, "", "", pathlib.PurePath(""), -1, -1
    )
    parent_map[OptionID(-1)] = []
    for option in options:
        if option_key(option) == option_key(prev_unique):
            duplicate_ids[option.uid] = prev_unique.uid
            zipped_supprs = zip(parent_map[option.uid], parent_map[prev_unique.uid])
            for dupl_suppr, orig_suppr in zipped_supprs:
                assert suppr_key(dupl_suppr) == suppr_key(orig_suppr), (
                    "Expected the sorted parent maps lists to match up the suppressions generated."
                )
                duplicate_suppr_map[dupl_suppr.uid] = orig_suppr.uid
        else:
            prev_unique = option

    # Mutate existing supprs list
    supprs[:] = [s for s in supprs if s.uid not in duplicate_suppr_map]
    deduplicated_opts = [o for o in options if o.uid not in duplicate_ids]
    return (deduplicated_opts, duplicate_ids, duplicate_suppr_map)


def get_frozen_suppressions(
    options: Iterable[Option],
    suppressions: Iterable[Suppression],
    frozen: List[List[str]],
    unused_defaults: bool,
) -> Set[SuppressionID]:
    """Returns set of suppression ids that the user has indicated are frozen."""

    def path_matches(opt: Option, tested: str) -> bool:
        if tested == "":
            return True
        if tested == "<command line>" and opt.filename == "<command line>":
            return True
        return opt.full_filename.match(tested)

    def match_int(test: int, string: str) -> bool:
        if string == "":
            return True
        try:
            conv = int(string)
            return conv == test
        except ValueError as e:
            raise TypeError(
                f"Frozen suppressions expected an integer here got {string}"
            ) from e

    path_set: defaultdict[str, List[int]] = defaultdict(list)
    for i, item in enumerate(frozen):
        path, *_ = item
        path_set[path].append(i)

    frozen_opt_ids: defaultdict[OptionID, Set[str]] = defaultdict(set)
    for opt in options:
        # Always consider built in options to be frozen
        if opt.filename == "<builtin-default>":
            frozen_opt_ids[opt.uid].add("")
            continue
        for path, indices in path_set.items():
            if path_matches(opt, path):
                for idx in indices:
                    _, option_text, pattern, line, col = frozen[idx]
                    if (
                        (
                            option_text == ""
                            or re.fullmatch(option_text, opt.option_text)
                        )
                        and match_int(opt.line_num, line)
                        and match_int(opt.col_num, col)
                    ):
                        frozen_opt_ids[opt.uid].add(pattern)

    frozen_supprs: Set[SuppressionID] = set()
    for suppr in suppressions:
        # If the user requests default suppression set enables to be frozen, freeze them
        if not unused_defaults and suppr.is_dss and suppr.is_enable:
            frozen_supprs.add(suppr.uid)
            continue
        patterns: Optional[Set[str]] = frozen_opt_ids.get(suppr.option_id, None)
        if patterns is not None and (
            "" in patterns
            or any(re.fullmatch(p, suppr.param_pattern) for p in patterns)
        ):
            frozen_supprs.add(suppr.uid)

    return frozen_supprs


def task_gen(task_range: range) -> Generator[str, None, None]:
    """A generator which returns the task and total one at a time."""
    for num in task_range:
        yield f"{num}/{task_range.stop - 1}"


def convert_to_relative_paths(
    project_dir: pathlib.PurePath, options: Iterable[Option]
) -> None:
    """Uses the project directory to modify the options to have relative paths."""
    for opt in options:
        with contextlib.suppress(ValueError):
            opt.full_filename = opt.full_filename.relative_to(project_dir)


def load_from_files(config: Config) -> LoadedFileInformation:
    """Returns information loaded from files to process."""
    with open(config.metadata, mode="rb") as f:
        try:
            metadata = Metadata(**json.load(f))
        except TypeError as e:
            raise ProbableMisconfig(Metadata, config.metadata) from e

    task_count = 4 + (1 if config.process_diagnostics_file else 0)
    task = task_gen(range(2, task_count + 1))  # Metadata is already done
    options = load_json_from_file(
        config.options,
        get_dataclass_obj_hook(Option, config.is_windows),
        metadata.options_written,
        next(task),
        "options",
    )

    suppressions = load_json_from_file(
        config.suppressions,
        get_dataclass_obj_hook(Suppression, config.is_windows),
        metadata.suppressions_written,
        next(task),
        "suppressions",
    )

    # Adjust the suppressions to not use duplicate option IDs
    suppressions = list(suppressions)
    options, _, duplicate_suppression_ids = deduplicate_options(options, suppressions)
    convert_to_relative_paths(config.project_dir, options)

    frozen_supprs = get_frozen_suppressions(
        options, suppressions, config.frozen, config.report_unused_default_enables
    )

    diag_info = DiagnosticTableInfo()
    if config.process_diagnostics_file:
        diag_info.from_json_file(
            config.messages,
            metadata.diagnostics_written,
            next(task),
            config.is_windows,
            "diagnostics",
        )

    orbits = (
        OrbitTableInfo(duplicate_suppression_ids)
        if config.only_unused_and_impotent
        else VoteCollectingOrbitTableInfo(duplicate_suppression_ids)
    )
    orbits.from_json_file(
        config.orbits, metadata.orbits_written, next(task), config.is_windows, "orbits"
    )

    return LoadedFileInformation(
        options, suppressions, diag_info, orbits, frozen_supprs
    )


###
# Data Processing
###

OptParts = Dict[OptionID, Set[str]]


def collect_option_parts(
    supprs: Iterable[Suppression], ids: Set[SuppressionID], invert: bool = False
) -> OptParts:
    """
    Return mapping of OptionIDs to pattern strings which correspond to 'ids'.

    supprs: Iterable of all Suppression objects
    ids: Iterable of IDs of Suppression that we are interested in.
    """
    all_opt_parts: defaultdict[OptionID, Dict[str, bool]] = defaultdict(dict)
    for suppression in supprs:
        all_opt_parts[suppression.option_id].setdefault(
            suppression.param_pattern, False
        )
        if suppression.uid in ids:
            all_opt_parts[suppression.option_id][suppression.param_pattern] = True

    def keys_mapped_true(mapping: Dict[T, bool]) -> Set[T]:
        """Returns set of keys mapped to True or False if 'invert' True."""
        of_interest = filter(lambda i: i[1] != invert, mapping.items())
        return set(map(lambda i: i[0], of_interest))

    # Transform dict values into a set that only contains patterns mapped to True
    interesing_parts = ((k, keys_mapped_true(v)) for k, v in all_opt_parts.items())
    # Remove options which all parts and have an empty set
    return dict(filter(lambda i: i[1], interesing_parts))


class VotingPool(Generic[E]):
    """Contains related encounters whose voters overlap."""

    def __init__(self, first: E, frozen: Set[SuppressionID]) -> None:
        self.encounters: List[E] = []
        # Is the union of all suppressions ids in the contained votes
        self.union: Set[SuppressionID] = set()
        self.__add(first, frozen)

    def __add(self, encounter: E, frozen: Set[SuppressionID]) -> None:
        """Adds encounter to this pool."""
        self.union.update(encounter.all_effective_voters() - frozen)
        self.encounters.append(encounter)

    def add_if_belongs(self, candidate: E, frozen: Set[SuppressionID]) -> bool:
        """
        Returns True if this 'candidate' belongs in this pool and adds it.

        Voting information belongs on the pool if any of the suppressions that touch the
        vote are already in this pool.
        """
        if self.union.isdisjoint(candidate.all_effective_voters()):
            return False
        self.__add(candidate, frozen)
        return True

    def __repr__(self) -> str:
        """Returns a string capable of representing this object's state."""
        return f"Pool: {self.encounters}"


def create_voting_pools(
    votes: Set[DiagnosticEncounter], frozen_supprs: Set[SuppressionID]
) -> Tuple[List[VotingPool], List[VotingPool]]:
    """Returns list of voting pools of related votes."""
    voting_pools: List[VotingPool[EncounterVotes]] = []
    overrider_pools: List[VotingPool[EncounterOverriders]] = []

    def add_or_extend_pools(encounter: E, pools: List[VotingPool[E]]) -> None:
        for pool in pools:
            if pool.add_if_belongs(encounter, frozen_supprs):
                break
        else:
            pools.append(VotingPool(encounter, frozen_supprs))

    for vote in votes:
        if isinstance(vote, EncounterVotes):
            add_or_extend_pools(vote, voting_pools)
        elif isinstance(vote, EncounterOverriders):
            add_or_extend_pools(vote, overrider_pools)
        else:
            raise ValueError("Unexpected voter type")

    return voting_pools, overrider_pools


def find_voters_to_remove(
    pools: List[VotingPool[E]], frozen: Set[SuppressionID]
) -> Set[SuppressionID]:
    """Returns which suppressions can be removed in an voting pool."""
    removed_supprs: Set[SuppressionID] = set()
    for pool in pools:
        usefulness: defaultdict[SuppressionID, int] = defaultdict(int)
        for encounter in pool.encounters:
            for suppr, val in encounter.get_useful_votes().items():
                usefulness[suppr] += val
        for suppr, _ in sorted(usefulness.items(), key=lambda i: i[1]):
            if suppr in frozen:
                continue
            if all(v.could_remove(suppr) for v in pool.encounters):
                for e in pool.encounters:
                    e.do_remove(suppr)
                    removed_supprs.add(suppr)
    return removed_supprs


@dataclasses.dataclass
class UnusedParts:
    """Contains information about the unused options found during analysis."""

    options: Iterable[Option]
    unused: OptParts
    overlapping: OptParts
    redundant: OptParts

    def __post_init__(self):
        """Asserts the options have already been deduplicated."""
        assert deduplicate_options(self.options)[0] == self.options, (
            "Expected options to already be deduplicated"
        )

    def fold_into(self, other: "UnusedParts") -> None:
        """Inserts results from run 'other' into this object."""
        # Put the options from this object into their own unique UID range. This allows the
        # existing duplicate function to process them and return UID which refer to
        # either this object's options or the other's uniquely.
        id_offset: int = max(o.uid for o in other.options) + 1
        for option in self.options:
            option.uid = OptionID(option.uid + id_offset)

        self.options, dupl_map, _ = deduplicate_options(
            itertools.chain(other.options, self.options)
        )
        assert all(k >= OptionID(id_offset) for k in dupl_map), (
            "Didn't expect duplicates in origin set"
        )

        mapped_to: Set[OptionID] = set(dupl_map.values())

        def combine(
            this_map: OptParts, other_map: OptParts, to_upgrade: OptParts
        ) -> Tuple[OptParts, OptParts]:
            """Returns combined unused parts between results."""
            # This is map that will contain options that appear between both maps,
            # deduplicating using dupl_map as needed. This starts off with items in the
            # other map that are not mapped to and only appear in the other set, or are
            # in the set that can be upgraded.
            combined: OptParts = {
                k: v
                for k, v in other_map.items()
                if k not in mapped_to or k in to_upgrade
            }
            # Items for which there could be an upgrade in a further iteration. Start by
            # populating any items in the other map which are mapped to.
            possible_upgrades: OptParts = {
                k: v for k, v in other_map.items() if k in mapped_to
            }

            for opt_id, patterns in this_map.items():
                # Adjust id ranges for this id
                opt_id = OptionID(id_offset + opt_id)
                if opt_id in dupl_map:
                    new_id = dupl_map[opt_id]
                    if new_id in other_map:
                        combined[new_id] = patterns & other_map[new_id]
                        del possible_upgrades[new_id]
                    elif new_id in to_upgrade:
                        combined[new_id] = patterns & to_upgrade[new_id]
                        # If the id came from this map, then it might be not be in the
                        # possible set, that is fine
                        possible_upgrades.pop(new_id, None)
                    else:
                        possible_upgrades[new_id] = (
                            possible_upgrades.get(new_id, set()) | patterns
                        )
                else:
                    combined[opt_id] = patterns
            return combined, possible_upgrades

        self.unused, possible_upgrades = combine(self.unused, other.unused, {})
        self.overlapping, _ = combine(
            self.overlapping, other.overlapping, possible_upgrades
        )
        self.redundant, _ = combine(self.redundant, other.redundant, possible_upgrades)


def gather_unused(info: LoadedFileInformation) -> UnusedParts:
    """Returns unused, overlapping, and redundant option parts from loaded information."""
    with long_process("Processing Information"):
        vote_set = info.orbit_info.get_relevant_voting_information(info.diag_info)
        # This is a big table that we're done with now
        del info.diag_info

        useful_supprs = info.orbit_info.get_useful_suppressions(info.suppressions)
        # We're done with the large orbit table now too
        del info.orbit_info

        unused_opt_parts = collect_option_parts(
            info.suppressions, useful_supprs | info.frozen_supprs, invert=True
        )

        voting_pools, overrider_pools = create_voting_pools(
            vote_set, info.frozen_supprs
        )
        overrider_patterns = collect_option_parts(
            info.suppressions,
            find_voters_to_remove(overrider_pools, info.frozen_supprs),
        )
        del overrider_pools

        redundant = collect_option_parts(
            info.suppressions, find_voters_to_remove(voting_pools, info.frozen_supprs)
        )

    return UnusedParts(
        unused=unused_opt_parts,
        overlapping=overrider_patterns,
        redundant=redundant,
        options=info.options,
    )


###
# Multiprocess Import
###


def log_resource_usage() -> None:
    """If resource is imported, then log the peak memory usage."""
    if RESOURCE:
        peak_mem = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / 1024
        logging.debug(f"Peak Memory {WORKER_NUM} {peak_mem} MB")


# 0 for parent process, increments by one for every child process
WORKER_NUM: int = 0


def worker(config: Config) -> UnusedParts:
    """Takes a configuration and produces the unused parts from it"""
    unused = gather_unused(load_from_files(config))
    log_resource_usage()
    return unused


def init_worker(lock, process_num) -> None:
    """Performs initialization of worker."""
    global WORKER_NUM
    with process_num.get_lock():
        process_num.value += 1
        WORKER_NUM = process_num.value
    if PROGRESS_BAR:
        assert lock is not None
        tqdm.tqdm.set_lock(lock)


###
# Main
###


class ShlexFromFileArgParser(argparse.ArgumentParser):
    """Argument parser that uses shlex to read lines in the fromfile."""

    def convert_arg_line_to_args(self, arg_line: str) -> List[str]:
        """Return list of arguments in an 'arg_line'."""
        return list(
            map(
                os.path.expandvars,
                map(os.path.expanduser, shlex.split(arg_line, comments=True)),
            )
        )


def parse_arguments(args: List[str]) -> argparse.Namespace:
    """Return configuration from given arguments."""
    parser = ShlexFromFileArgParser(
        description="Detects unused/unneeded PC-lint Plus suppression options",
        fromfile_prefix_chars="@",
    )

    parser.add_argument(
        "-d",
        "--diagnostic-data",
        required=True,
        nargs=7,
        action="append",
        metavar=(
            "options",
            "messages",
            "suppressions",
            "orbits",
            "metadata",
            "project-dir",
            "is_windows",
        ),
        help="Diagnostic Accounting JSON files.",
    )
    parser.add_argument(
        "--freeze",
        action="append",
        metavar=("file", "option-text", "pattern", "line", "column"),
        nargs=5,
        help="Will consider the specified option(s) as used and necessary.",
    )
    parser.add_argument(
        "--report-unused-default-enables",
        action="store_true",
        help="Will report +e options that don't have parameters as unused if no uses are found.",
    )
    parser.add_argument(
        "--process-diagnostics-file",
        action="store_true",
        help="Processes the diagnostics file which provides some extra assertions to ensure the script is working correctly.",
    )
    parser.add_argument(
        "--only-unused-and-impotent",
        action="store_true",
        help="Skip processing redundant options or overlapping overriders.",
    )
    parser.add_argument(
        "--concurrent-processes",
        type=int,
        default=os.cpu_count(),
        help="Maximum number of processes to be spawned for processing multiple runs.",
    )

    return parser.parse_args(args)


def output_option_parts(options: Iterable[Option], id_patterns: OptParts) -> None:
    """Prints 'options' that appear in 'id_patterns'."""
    for option in filter(lambda o: o.uid in id_patterns, options):
        patterns = id_patterns[option.uid]
        patterns_str = f" Patterns = [{set(patterns)}]" if patterns != {""} else ""
        print(str(option) + patterns_str)


def main() -> None:
    """Processes command line arguments."""
    args = parse_arguments(sys.argv[1:])

    configs: List[Config] = []
    for opt, mesg, suppr, orbit, meta, d, is_windows in args.diagnostic_data:
        windows_paths = os.name == "nt"
        if is_windows == "0":
            windows_paths = False
        elif is_windows == "1":
            windows_paths = True
        configs.append(
            Config(
                options=pathlib.Path(opt),
                messages=pathlib.Path(mesg),
                suppressions=pathlib.Path(suppr),
                orbits=pathlib.Path(orbit),
                metadata=pathlib.Path(meta),
                project_dir=(
                    pathlib.Path(d) if d != "" else pathlib.Path.cwd().absolute()
                ),
                is_windows=windows_paths,
                frozen=args.freeze or [],
                report_unused_default_enables=args.report_unused_default_enables,
                only_unused_and_impotent=args.only_unused_and_impotent,
                process_diagnostics_file=args.process_diagnostics_file,
            )
        )

    assert configs, "Must have at least one configured run"
    output = UnusedParts([], {}, {}, {})
    if len(configs) == 1 or args.concurrent_processes == 1:
        for config in configs:
            output.fold_into(worker(config))
    else:
        lock = None
        process_num = multiprocessing.Value("i", 0)
        if PROGRESS_BAR:
            tqdm.tqdm.set_lock(multiprocessing.RLock())
            lock = tqdm.tqdm.get_lock()
        with long_process("Processing multiple runs"), multiprocessing.Pool(
            min(args.concurrent_processes, len(configs)),
            initializer=init_worker,
            initargs=(lock, process_num),
        ) as pool:
            for result in pool.imap_unordered(worker, configs):
                output.fold_into(result)

    print("Unused or Impotent Options")
    output_option_parts(output.options, output.unused)

    print("\nOverlapping overriders")
    output_option_parts(output.options, output.overlapping)

    print("\nRedundant options")
    output_option_parts(output.options, output.redundant)

    log_resource_usage()


if __name__ == "__main__":
    main()
