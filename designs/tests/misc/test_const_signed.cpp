/******************************************************************************
* Copyright (c) 2026, Patrick Stewart. All rights reserved.
*
* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception.
*
*****************************************************************************/

#include "sct_assert.h"
#include <systemc.h>

// Signed literals which are sized or based (non-decimal) must be signed
// in Verilog, otherwise operation with negative signed variable is done
// as unsigned. Uses variables with literals of the same type, so there is
// no implicit cast and result is the same for all platforms.
struct A : public sc_module
{
    sc_signal<sc_int<32>> s;
    sc_signal<bool> o;

    SC_HAS_PROCESS(A);

    explicit A(const sc_module_name& name) : sc_module(name)
    {
        SC_METHOD(constMeth);
        sensitive << s;
    }

    void constMeth()
    {
        long l = s.read();
        long long ll = s.read();
        int i = s.read();
        sc_int<16> x = s.read();
        bool b;

        // 32bit and wider literals, negative @l/@ll gives true
        b = l < 10000000000;
        b = ll < 10000000000LL;

        // Non-decimal literals, negative @i gives true
        b = i < 0xFF;
        b = i < 0b101;
        b = i < 0777;

        // Decimal literals not based
        b = i < 1;
        b = i < 100;

        // Unsigned type literals not signed
        b = (unsigned char)0xFF > i;
        b = sc_uint<8>(0xFF) > i;
        b = (sc_uint<4>)0xF > x;

        // Signed type literal with top bit set is negative
        b = sc_int<4>(0xF) < x;

        o = b;
    }
};

int sc_main(int argc, char **argv)
{
    A a{"a"};
    sc_start();

    return 0;
}
