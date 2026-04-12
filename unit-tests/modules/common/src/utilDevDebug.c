/**
 * \file utilDevDebug.c
 * \brief redirect debug printf to the port of choice
 **/

#include "utilDevDebug.h"

#include "m_string.h"
#include "targetSleep.h"

/* if we are unit testing we don't want to block on an assert */
#if DD_UNIT_TESTING
    #define ASSERT_STATE_ACTIVE     break
    #define ASSERT_STATE_RUN        have_entered_already = false
    #define DD_ASSERT_TRIGGER_COUNT (0U)
#else
    #define ASSERT_STATE_ACTIVE
    #define ASSERT_STATE_RUN
    #define DD_ASSERT_TRIGGER_COUNT (200U)
#endif


#define DD_ASSERT_FILENMAE_SIZE   (256U)
#define DD_ASSERT_FUNCTION_SIZE   (64U)
#define DD_ASSERT_EXPRESSION_SIZE (64U)

static char f_assert_filename[DD_ASSERT_FILENMAE_SIZE];
static char f_assert_function[DD_ASSERT_FUNCTION_SIZE];
static char f_assert_expression[DD_ASSERT_EXPRESSION_SIZE];
static int32_t f_assert_line_number;


/* call back functions for assert events */
/* place the system in a safe state  */
static pf_safe_state_t f_safe_state_handler = NULL;
/* consume any incoming messages */
static pf_consume_messages_t f_consumer_handler = NULL;
/* redirect output */
static pf_output_messages_t f_publisher_handler = NULL;


/**
 * \brief Private helper, blocking function on an assert event
 */
static void utilDevDebug_assertState(void)
{
    uint32_t sleep_count = 0;

    /* deliberately blocking as we are in a messed up state */
    for ( ;; ) {
        /* consume all incoming traffic */
        if ( f_consumer_handler != NULL ) {
            f_consumer_handler();
        }
        target_sleepMs(10U); /* sleep for 10ms */
        sleep_count++;

        if ( sleep_count > DD_ASSERT_TRIGGER_COUNT ) {
            /* send the ASSERT out on all ports */
            if ( f_publisher_handler != NULL ) {
                f_publisher_handler(f_assert_filename, f_assert_function,
                                    f_assert_expression, f_assert_line_number);
            }
            sleep_count = 0;
        }
        ASSERT_STATE_ACTIVE;
    }
}
/**
 * \brief Private module function that runs on an assert event, called by the
 * assert macros not intended to be called outside of this module
 * \param in_file - filename string
 * \param in_function - function name string
 * \param in_line_number - line number of offence
 * \param in_expression - asserted condition string
 */
void utilDevDebug_handleAssert(const char* in_file, const char* in_function,
                               int32_t in_line_number,
                               const char* in_expression)
{
    static bool have_entered_already = false;
    uint32_t length;

    if ( !have_entered_already ) {
        have_entered_already = true;

        /* save the filename */
        f_assert_filename[0U] = '\0';
        length                = (uint32_t)(sizeof(f_assert_filename));
        (void)m_strcat_s(f_assert_filename, length, in_file);
        /* save the function() */
        f_assert_function[0U] = '\0';
        length                = (uint32_t)(sizeof(f_assert_function));
        (void)m_strcat_s(f_assert_function, length, in_function);
        (void)m_strcat_s(f_assert_function, length, "()");
        /* save the line number */
        f_assert_line_number = in_line_number;
        /* save the (expression) */
        length                  = (uint32_t)(sizeof(f_assert_expression));
        f_assert_expression[0U] = '(';
        f_assert_expression[1U] = '\0';
        (void)m_strcat_s(f_assert_expression, length, in_expression);
        (void)m_strcat_s(f_assert_expression, length, ")");

        /* Place the system in a safe state */
        if ( f_safe_state_handler != NULL ) {
            f_safe_state_handler();
        }
        /* we do not return from this function */
        utilDevDebug_assertState();
        ASSERT_STATE_RUN;
    }
}

/**
 * \brief Initialise the debug system that handles assert events, call this
 * early on at boot up.
 * \param in_consumer - callback function to consume any incoming messages.
 *                       NULL if not applicable
 * \param in_publisher - callback function that sends the assert message to
 *                       a desired port. NULL if not applicable
 * \param in_safe_state - callback function that should be called on an
 *                       assert event which places the system in a safe state
 */
void utilDevDebug_initialise(pf_consume_messages_t in_consumer,
                             pf_output_messages_t in_publisher,
                             pf_safe_state_t in_safe_state)
{
    f_consumer_handler   = in_consumer;
    f_publisher_handler  = in_publisher;
    f_safe_state_handler = in_safe_state;
}

/*lint --flb*/
