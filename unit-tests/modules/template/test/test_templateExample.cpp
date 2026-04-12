#include <gtest/gtest.h>
#include <stdint.h>

#include "template_example.h"

using namespace testing;

/*
 * Tests
 */

TEST(testTemplateExample, CanMultiplyPositiveValues)
{
    EXPECT_EQ(templateExample_multiply(5, 3), 15);
}
