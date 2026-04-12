/**
 * \file platform.h
 * \brief decide what headers the application requires based on the target it
 * is being built for.
 * We also need this to tie 'int' to a type and comply with MISRA Directive 4.6
 * and to ensure the size of our types is what we are expecting.
 */
#ifndef PLATFORM_H__
#define PLATFORM_H__

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif /*__cplusplus */

#ifdef STM32G030xx
    #include "stm32g0xx_hal.h"
    #define PLATFORM_HAL_TO_BOOL(in_hal_value)                                 \
        ((in_hal_value == HAL_OK) ? true : false)
#endif /* STM32G030xx */

#ifdef STM32H743xx
    #include "stm32h7xx_hal.h"
    #define PLATFORM_HAL_TO_BOOL(in_hal_value)                                 \
        ((in_hal_value == HAL_OK) ? true : false)
#endif /* STM32H743xx */

#if DD_UNIT_TESTING
    #ifdef NEED_HAL_MOCK /* not all unit tests need a hal mock */
        #include "mockPlatform.h"
    #endif /* NEED_HAL_MOCK */
#endif


#ifdef __cplusplus
}
#endif /*__cplusplus */
#endif /* PLATFORM_H__ */
