/******************************************************************************
* SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception.
*****************************************************************************/

#include "systemc.h"

using namespace sc_core;

// Comparison of a signed operand with a non-negative SC literal of signed type.
// Both operands are signed, so the comparison is signed, as in C++ and SystemC,
// and the literal is signed in SV as in arithmetic operations (issue #101).
// C++ literals, negative literals and unsigned comparisons were right already.
class A : public sc_module {
public:
    sc_in<sc_int<4>>    a{"a"};
    sc_in<sc_int<36>>   b{"b"};
    sc_in<sc_uint<8>>   u{"u"};
    sc_out<bool>        y1{"y1"};
    sc_out<bool>        y2{"y2"};
    sc_out<bool>        y3{"y3"};
    sc_out<bool>        y4{"y4"};
    sc_out<bool>        y5{"y5"};
    sc_out<bool>        y6{"y6"};
    sc_out<bool>        y7{"y7"};
    sc_out<bool>        y8{"y8"};
    sc_out<bool>        y9{"y9"};

    SC_HAS_PROCESS(A);
    A(const sc_module_name& name) : sc_module(name) {
        SC_METHOD(narrow); sensitive << a;
        SC_METHOD(wide); sensitive << b;
        SC_METHOD(unchanged); sensitive << b << u;
    }

    // 4-bit operand: for a = -1 all three are true
    void narrow() {
        y1 = a.read() < sc_int<4>(2);
        y2 = a.read() < sc_int<4>(0);
        y3 = sc_int<4>(1) > a.read();
    }

    // 36-bit operand, wider than 32 bits: for b = -1 both are true
    void wide() {
        const sc_int<36> x = b.read();
        y4 = x < sc_int<36>(32768);
        y5 = x <= sc_int<36>(0);
    }

    // Forms which were translated right before: C++ literal, negative SC
    // literal, unsigned operand with unsigned literal
    void unchanged() {
        const sc_int<36> x = b.read();
        y6 = x < 0;
        y7 = x <= sc_int<36>(-1);
        y8 = u.read() < sc_uint<8>(2);
        y9 = x >= sc_int<36>(-5);
    }
};

class B_top : public sc_module {
public:
    sc_signal<sc_int<4>>    a{"a"};
    sc_signal<sc_int<36>>   b{"b"};
    sc_signal<sc_uint<8>>   u{"u"};
    sc_signal<bool>         y1{"y1"}, y2{"y2"}, y3{"y3"}, y4{"y4"}, y5{"y5"};
    sc_signal<bool>         y6{"y6"}, y7{"y7"}, y8{"y8"}, y9{"y9"};

    A a_mod{"a_mod"};

    SC_HAS_PROCESS(B_top);
    B_top(const sc_module_name& name) : sc_module(name) {
        a_mod.a(a); a_mod.b(b); a_mod.u(u);
        a_mod.y1(y1); a_mod.y2(y2); a_mod.y3(y3); a_mod.y4(y4); a_mod.y5(y5);
        a_mod.y6(y6); a_mod.y7(y7); a_mod.y8(y8); a_mod.y9(y9);
    }
};

int sc_main(int argc, char* argv[])
{
    B_top b_mod{"b_mod"};
    sc_start();
    return 0;
}
