/*lint ++flb*/
/**
 * \file utilDevDebug.h
 * \brief Debugging helper file for asserts and trace.
 * \note Some macros require build definition DD_TRACE_EN=1.
 *
 * Implementation macros:
 *
 * DD_TRACE - alias to printf which can be enabled/disabled
 *          - requires build definition DD_TRACE_EN=1
 *
 * DD_PRINTF - alias to printf. Enabled by default.
 *
 * DD_TRACE_ROUTE - prints function name and line number
 *          - requires build definition DD_TRACE_EN=1
 *
 * DD_ASSERT(condition) - custom assert macro will call a safe state function
 *          and block. Enabled by default.
 */
/* clang-format off */
#ifndef UTILDEVDEBUG_H__
#define UTILDEVDEBUG_H__

#ifdef __cplusplus
extern "C" {
#endif /*__cplusplus */

#include <stdbool.h>
#include <stdint.h>

#include "sys/cdefs.h"

#if DD_TRACE_EN || DD_UNIT_TESTING
    #include <stdio.h>
#endif

#if defined(STM32G030xx) || defined(STM32H743xx)
    #include "usart.h"
#endif

/**
 * \brief Compile time assert
 */
#define DD_STATIC_ASSERT(expr, diagnostic) _Static_assert(expr, diagnostic)

/**
 * \brief callback function to place the system in a safe state in an event
 * of an assert */
typedef void (*pf_safe_state_t)(void);

/**
 * \brief callback function to be used to consume any incoming messages
 * in the event of blowing an assert */
typedef void (*pf_consume_messages_t)(void);

/** \brief callback function to redirect output in the event of an assert
 * \param null terminated string of the filename
 * \param null terminated string of the function
 * \param null terminated string of the failed condition
 * \param line number of the failed condition
 */
typedef void (*pf_output_messages_t)(const char *, const char *, const char *, int32_t);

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
                              pf_safe_state_t in_safe_state);

/**
 * \brief Private module function that runs on an assert event, called by the
 * assert macros not intended to be called outside of this module
 * \param in_file - filename string
 * \param in_function - function name string
 * \param in_line_number - line number of offence
 * \param in_expression - asserted condition string
 */
void utilDevDebug_handleAssert(const char* in_file, const char* in_function,
    int32_t in_line_number, const char* in_expression);


/**
 * macro for the print function to use
 **/
#if DD_TRACE_EN || DD_UNIT_TESTING
    #define DD_PRINTF(...)  do{(void)printf(__VA_ARGS__); fflush(stdout); fflush(stderr);}while(false)
    #define DD_PRINT_ASSERT(...) do{(void)printf(__VA_ARGS__);}while(false)
#else
    #define DD_PRINTF(...)     ((void)0)
    #define DD_PRINT_ASSERT(...)     ((void)0)
#endif


#define __FUNC__ __func__
#ifdef __FILE_NAME__
    #define __FNAME__   __FILE_NAME__
#else
    #define __FNAME__   __FILE__
#endif /* __FILE_NAME__ */

/**
 * \brief DD_TRACE is a printf wrapper that works on the target on the
 * designated UART and on the host on stdout
 *
 * DD_TRACE_ROUTE is a handy way of printing where the code goes by printing
 * function name and line number
 */
#if DD_TRACE_EN
    #define DD_TRACE(...) DD_PRINTF(__VA_ARGS__)

    #define DD_ENTRY()  do{DD_TRACE("Entry %s()\n",__FUNC__);}while(false)
    #define DD_EXIT()   do{DD_TRACE("Exit %s()\n",__FUNC__);}while(false)

    #define DD_TRACE_ROUTE()                                                   \
        do {                                                                   \
            DD_TRACE("+ %s() L:%d\n", __FUNC__, __LINE__);                     \
        } while ( false )
#else
    #define DD_TRACE(...)    ((void)0)
    #define DD_TRACE_ROUTE() ((void)0)
    #define DD_ENTRY() ((void)0)
    #define DD_EXIT() ((void)0)
#endif /* DD_TRACE_EN */

/**
 * \brief DD_ASSERT is a wrapper for an assert function that does not halt it
 * works on the target by printing to the designated UART port the offending
 * function name and line number of the failed condition. On the host it prints
 * to stdout
 */
  /* when we are unit testing we may want to handle asserts differently  */
  #if DD_UNIT_TESTING
      #include "util_UTWrapper.h"
      #define TEST_CONDITION_FN( fname, module, line, condition)               \
      do{ util_UTWrapper_Assert( fname, module, line, condition); }while(false)
  #else
      #define TEST_CONDITION_FN( fname, module, line, condition) ((void)0)
  #endif /* DD_UNIT_TESTING */

  /**
   * macro to define our own version of assert that does no evil
   **/
  #define DD_ASSERT(bCondition)                                                \
      do {                                                                     \
          if ( bCondition ){}else{                                             \
            DD_PRINT_ASSERT(                                                   \
                "\nBUG! ASSERTION FAILED in: :\n%s %s(), L:%d, A:(%s)\n\n",    \
                    __FNAME__, __FUNC__, __LINE__, #bCondition);               \
                utilDevDebug_handleAssert(__FNAME__,  __FUNC__, __LINE__,     \
                                                    #bCondition);              \
                TEST_CONDITION_FN( __FNAME__, __FUNC__, __LINE__,              \
                    #bCondition);                                              \
          }                                                                    \
      } while ( false )


#ifdef __cplusplus
}
#endif /*__cplusplus */

#endif /* UTILDEVDEBUG_H__ */
/* clang-format on */
/*lint --flb*/
