
#include <gtest/gtest.h>
#include <iomanip>

#include "m_string.h"
#include "utilDevDebug.h"

using namespace testing;

/* clang-format off */
static const float64_t tLut[] = {
    /* zero */
    0,
    /* smallest round up */
    -999999999.999999999,
    /* biggest round up */
    999999999.999999999,
    /* travelling 1, negative number */
    -100000000.0000000000,
    -010000000.0000000000,
    -001000000.0000000000,
    -000100000.0000000000,
    -000010000.0000000000,
    -000001000.0000000000,
    -000000100.0000000000,
    -000000010.0000000000,
    -000000001.0000000000,
    -000000000.1000000000,
    -000000000.0100000000,
    -000000000.0010000000,
    -000000000.0001000000,
    -000000000.0000100000,
    -000000000.0000010000,
    -000000000.0000001000,
    -000000000.0000000100,
    -000000000.0000000010,
    -000000000.0000000001,
    /* 9 */
    -900000000.0000000000,
    -090000000.0000000000,
    -009000000.0000000000,
    -000900000.0000000000,
    -000090000.0000000000,
    -000009000.0000000000,
    -000000900.0000000000,
    -000000090.0000000000,
    -000000009.0000000000,
    -000000000.9000000000,
    -000000000.0900000000,
    -000000000.0090000000,
    -000000000.0009000000,
    -000000000.0000900000,
    -000000000.0000090000,
    -000000000.0000009000,
    -000000000.0000000900,
    -000000000.0000000090,
    -000000000.0000000009,

    /* travelling 1, positive number */
    100000000.0000000000,
    010000000.0000000000,
    001000000.0000000000,
    000100000.0000000000,
    000010000.0000000000,
    000001000.0000000000,
    000000100.0000000000,
    000000010.0000000000,
    000000001.0000000000,
    000000000.1000000000,
    000000000.0100000000,
    000000000.0010000000,
    000000000.0001000000,
    000000000.0000100000,
    000000000.0000010000,
    000000000.0000001000,
    000000000.0000000100,
    000000000.0000000010,
    000000000.0000000001,
    /* 9 */
    900000000.0000000000,
    090000000.0000000000,
    009000000.0000000000,
    000900000.0000000000,
    000090000.0000000000,
    000009000.0000000000,
    000000900.0000000000,
    000000090.0000000000,
    000000009.0000000000,
    000000000.9000000000,
    000000000.0900000000,
    000000000.0090000000,
    000000000.0009000000,
    000000000.0000900000,
    000000000.0000090000,
    000000000.0000009000,
    000000000.0000000900,
    000000000.0000000090,
    000000000.0000000009,

    /* all digits positive */
    1.023456789,
    9.0234567891,
    /* all digits negative */
    -1.023456789,
    -9.0234567891,
    /* misc */
    -99.99,
    1.23,
    -1.23,
    1.1e1,
    1.234e7,
    1.234e9,

};
/* clang-format on */


/* m_strlen_s */


TEST(strlen, Ret0NullPtr)
{
    EXPECT_TRUE(0 == m_strlen_s(0, 123));
}

TEST(strlen, Ret0NoNullTerm)
{
    const uint8_t badStr[] = "123";

    EXPECT_TRUE(0 == m_strlen_s((const char*)(badStr), 2));
    (void)(badStr);
}

TEST(strlen, Ret01stCharNullTerm)
{
    const uint8_t badStr[] = "0123";

    EXPECT_TRUE(0 == m_strlen_s((const char*)(badStr), 2));
    (void)(badStr);
}

TEST(strlen, Ret0NullTermOutBounds)
{
    EXPECT_TRUE(0 == m_strlen_s("Hello world!", 5));
}

TEST(strlen, Ret12HelloWorld)
{
    EXPECT_TRUE(12 == m_strlen_s("Hello world!", 123));
}

/* m_strcat_s */

TEST(strcat, Ret0NullPtrOnSrc)
{
    const char unused[] = "unused";

    EXPECT_TRUE(0 == m_strcat_s(0, 1, unused));
}

TEST(strcat, Ret0NullPtrDest)
{
    char unused[] = "unused";

    EXPECT_TRUE(0 == m_strcat_s(unused, 1, 0));
}

TEST(strcat, Ret0ZeroDestSize)
{
    const char unused[] = "unused";
    char foo[]          = "foo";

    EXPECT_TRUE(0 == m_strcat_s(foo, 0, unused));
}

TEST(strcat, Append2emptySrcNdoesNotFit)
{
    const char src[] = "foo";
    char dest[2]     = "\0";

    EXPECT_TRUE(0 == m_strcat_s(dest, 2, src));
    EXPECT_TRUE(0 == strcmp("\0", dest));
}

TEST(strcat, Append2emptySrc)
{
    const char src[] = "foo";
    char dest[4];
    uint32_t destLen = sizeof(dest);
    dest[0]          = '\0';
    EXPECT_TRUE(3 == m_strcat_s(dest, destLen, src));
    EXPECT_TRUE(0 == strcmp("foo", dest));
}

TEST(strcat, Append2nonEmptySrc)
{
    const char src[] = "foo";
    char dest[]      = {'b', 'a', 'r', '\0', '1', '2', '3'};
    uint32_t destLen = sizeof(dest);

    EXPECT_TRUE(6 == m_strcat_s(dest, destLen, src));
    EXPECT_TRUE(0 == strcmp("barfoo", dest));
}


/* m_itoa_s */

TEST(itoa, Ret0NullPtrDest)
{
    EXPECT_TRUE(0 == m_itoa_s(0, 0, 123));
}

TEST(itoa, Ret0bufSz0)
{
    char unused[] = "unused";
    EXPECT_TRUE(0 == m_itoa_s(0, unused, 0));
}

TEST(itoa, Ret0buf2small)
{
    char unused[1];
    uint32_t destLen = sizeof(unused);

    EXPECT_TRUE(0 == m_itoa_s(0, unused, destLen));
}

TEST(itoa, ConvNums)
{
    char dest[12];
    uint32_t destLen = sizeof(dest);

    EXPECT_TRUE(1 == m_itoa_s(0, dest, destLen));
    EXPECT_TRUE(0 == strcmp("0", dest));

    EXPECT_TRUE(4 == m_itoa_s(-723, dest, destLen));
    EXPECT_TRUE(0 == strcmp("-723", dest));

    EXPECT_TRUE(3 == m_itoa_s(123, dest, destLen));
    EXPECT_TRUE(0 == strcmp("123", dest));

    EXPECT_TRUE(11 == m_itoa_s(-1023456789, dest, destLen));
    EXPECT_TRUE(0 == strcmp("-1023456789", dest));

    EXPECT_TRUE(10 == m_itoa_s(1023456789, dest, destLen));
    EXPECT_TRUE(0 == strcmp("1023456789", dest));

    EXPECT_TRUE(11 == m_itoa_s(-2147483648, dest, destLen));
    EXPECT_TRUE(0 == strcmp("-2147483648", dest));

    EXPECT_TRUE(10 == m_itoa_s(2147483647, dest, destLen));
    EXPECT_TRUE(0 == strcmp("2147483647", dest));
}


/* m_utoa_s */

TEST(utoa, Ret0NullPtrDest)
{
    EXPECT_TRUE(0 == m_utoa_s(0, 0, 123));
}

TEST(utoa, Ret0bufSz0)
{
    char unused[] = "unused";
    EXPECT_TRUE(0 == m_utoa_s(0, unused, 0));
}

TEST(utoa, Ret0buf2small)
{
    char unused[1];
    uint32_t destLen = sizeof(unused);

    EXPECT_TRUE(0 == m_utoa_s(0, unused, destLen));
}

TEST(utoa, ConvNums)
{
    char dest[11];
    uint32_t destLen = sizeof(dest);

    EXPECT_TRUE(1 == m_utoa_s(0, dest, destLen));
    EXPECT_TRUE(0 == strcmp("0", dest));

    EXPECT_TRUE(10 == m_utoa_s(1023456789, dest, destLen));
    EXPECT_TRUE(0 == strcmp("1023456789", dest));

    EXPECT_TRUE(10 == m_utoa_s(4294967295, dest, destLen));
    EXPECT_TRUE(0 == strcmp("4294967295", dest));
}


void test_m_ftoa_helper(uint32_t pr, const char* str_pr)
{
    char str[23];
    char libstr[23];
    uint32_t strLen = sizeof(str);
    uint32_t u32Ix  = 0;

    do {
        /* keep for debug DD_TRACE("\ntest-case pr=%d [%d] f=%f\n", pr, u32Ix, tLut[u32Ix]);*/
        uint32_t len    = m_ftoa_s(tLut[u32Ix], str, strLen, pr);
        uint32_t liblen = snprintf(&libstr[0], 23, str_pr, tLut[u32Ix]);
        /* keep for debug DD_TRACE("##########result [%s]\n", str);
        DD_TRACE(">>>>>>>>snprintf [%s]\n", libstr);*/
        EXPECT_TRUE(0 == strcmp(str, libstr));
        EXPECT_TRUE(len == liblen);

        u32Ix++;
    } while ( u32Ix < (sizeof(tLut) / sizeof(float64_t)) );
}

/* m_ftoa_s */

TEST(ftoa, Ret0NullPtrDest)
{
    EXPECT_TRUE(0 == m_ftoa_s(0, 0, 23, 10));
}

TEST(ftoa, Ret0bufSz0)
{
    char unused[] = "unused";
    EXPECT_TRUE(0 == m_ftoa_s(0, unused, 0, 10));
}

TEST(ftoa, Ret0buf2small)
{
    char unused[1];
    uint32_t destLen = sizeof(unused);

    EXPECT_TRUE(0 == m_ftoa_s(0, unused, destLen, 10));
}

TEST(ftoa, ConvIfPrecGtr0)
{
    char str[23];
    uint32_t strLen = sizeof(str);
    char libstr[23];

    uint32_t len    = m_ftoa_s(1.23, str, strLen, 11);
    uint32_t liblen = snprintf(&libstr[0], 23, "%.10f", 1.23);
    /* keep for debug DD_TRACE("##########result [%s]\n", str);
    DD_TRACE(">>>>>>>>snprintf [%s]\n", libstr);*/
    EXPECT_TRUE(0 == strcmp(str, libstr));
    EXPECT_TRUE(len == liblen);
}


TEST(ftoa, MaxPrec10f)
{
    test_m_ftoa_helper(10U, "%.10f");
}
TEST(ftoa, MinPrec1f)
{
    test_m_ftoa_helper(1U, "%.1f");
}

TEST(ftoa, MinPrec6f)
{
    test_m_ftoa_helper(6U, "%.6f");
}

/* m_strstr_s */
TEST(strstr, BadParams)
{
    const char* foo = "foo";
    EXPECT_TRUE(NULL == m_strstr_s(NULL, 10, foo, 10));
    EXPECT_TRUE(NULL == m_strstr_s(foo, 0, foo, 10));
    EXPECT_TRUE(NULL == m_strstr_s(foo, 10, NULL, 10));
    EXPECT_TRUE(NULL == m_strstr_s(foo, 10, foo, 0));
    EXPECT_TRUE(NULL == m_strstr_s("\0", 10, foo, 10));
    EXPECT_TRUE(NULL == m_strstr_s(foo, 10, "\0", 10));
}
TEST(strstr, EqualStrs)
{
    const char* foo = "foo";
    uint32_t uiLen  = m_strlen_s(foo, 5);

    EXPECT_TRUE(foo == m_strstr_s(foo, uiLen, foo, uiLen));
}

TEST(strstr, ArinBar)
{
    const char* bar    = "bar";
    const char* result = bar;
    result++;
    EXPECT_TRUE(result == m_strstr_s(bar, 3, "ar", 2));
}

TEST(strstr, IsFound)
{
    const char* pStr  = "set_field_number 123 12.3";
    uint32_t uiStrlen = m_strlen_s(pStr, 30);
    const char* pSub  = "set_field_number";
    uint32_t uiSublen = m_strlen_s(pSub, 30);
    char* result      = (char*)(pStr);
    EXPECT_TRUE(result == m_strstr_s(pStr, uiStrlen, pSub, uiSublen));
    result += uiSublen + 1;
    EXPECT_TRUE(result == m_strstr_s(pStr, uiStrlen, "123", 3));
    result += 3 + 2;
    EXPECT_TRUE(result == m_strstr_s(pStr, uiStrlen, "2.3", 3));
}

TEST(strstr, IsNotFound)
{
    const char* pStr  = "set_field_number 123 12.3";
    uint32_t uiStrlen = m_strlen_s(pStr, 30);

    EXPECT_TRUE(NULL == m_strstr_s(pStr, uiStrlen, "1.2", 3));
}
