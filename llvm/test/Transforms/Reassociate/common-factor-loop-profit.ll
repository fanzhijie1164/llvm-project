; RUN: opt < %s -passes='reassociate,loop-mssa(licm)' -verify-each -reassociate-common-factor-extraction-check -S | FileCheck %s --check-prefix=LICM
; RUN: opt < %s -passes=reassociate -S -o %t
; RUN: opt < %s -passes=reassociate -reassociate-common-factor-extraction-check=false -S | diff %t -
; RUN: opt < %s -passes=reassociate -S | FileCheck %s --check-prefix=DEFAULT
; RUN: opt < %s -passes=reassociate -reassociate-common-factor-extraction-check -S | FileCheck %s --check-prefix=CHECK

; The option is disabled by default, preserving the original extraction.
define i32 @default_behavior(i32 %a, i32 %b, i32 %i) {
entry:
  %ab = mul i32 %a, %b
  %ai = mul i32 %a, %i
  %sum = add i32 %ab, %ai
  ret i32 %sum
}
; DEFAULT-LABEL: define i32 @default_behavior(
; DEFAULT: %reass.add = add i32 %i, %b
; DEFAULT: %reass.mul = mul i32 %reass.add, %a

; Keep a*b + 16 available for LICM when the check is enabled.
; DEFAULT-LABEL: define i32 @skip_unprofitable(
; DEFAULT: %reass.add = add i32 %i, %b
; DEFAULT: %reass.mul = mul i32 %reass.add, %a
define i32 @skip_unprofitable(i32 %a, i32 %b, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %ab = mul i32 %a, %b
  %ai = mul i32 %a, %i
  %sum = add i32 %ab, %ai
  %result = add i32 %sum, 16
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %result
}
; CHECK-LABEL: define i32 @skip_unprofitable(
; CHECK: %ab = mul i32 %b, %a
; CHECK: %ai = mul i32 %i, %a
; CHECK: %sum = add i32 %ab, 16
; CHECK: %result = add i32 %sum, %ai

; Both a and b are common to two products. Extracting the pair saves one
; multiply per loop iteration, even though each remaining factor varies.
define i32 @extract_factor_group(i32 %a, i32 %b, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %j = phi i32 [ 2, %entry ], [ %jnext, %loop ]
  %ai = mul i32 %a, %i
  %aib = mul i32 %ai, %b
  %aj = mul i32 %a, %j
  %ajb = mul i32 %aj, %b
  %result = add i32 %aib, %ajb
  %next = add i32 %i, 1
  %jnext = add i32 %j, 3
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %result
}
; CHECK-LABEL: define i32 @extract_factor_group(
; CHECK: %reass.add = add i32 %j, %i
; CHECK: %benef.mul = mul i32 %b, %a
; CHECK: %reass.mul = mul i32 %benef.mul, %reass.add

; Matching opposite-sign constants are handled together as one factor.
define i32 @extract_mixed_sign(i32 %x, i32 %y, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %nx = mul i32 -5, %x
  %py = mul i32 5, %y
  %a = mul i32 %nx, %i
  %b = mul i32 %py, %i
  %sum = add i32 %a, %b
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %sum
}
; CHECK-LABEL: define i32 @extract_mixed_sign(
; CHECK: %neg = sub i32 0, %x
; CHECK: [[SUM:%.*]] = add i32 %y, %neg
; CHECK: [[SCALED:%.*]] = mul i32 [[SUM]], 5
; CHECK: [[RESULT:%.*]] = mul i32 [[SCALED]], %i

define i32 @overlap(i32 %x, i32 %y, i32 %z, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %j = phi i32 [ 2, %entry ], [ %step, %loop ]
  %ix = mul i32 %i, %x
  %ixj = mul i32 %ix, %j
  %iy = mul i32 %i, %y
  %iyj = mul i32 %iy, %j
  %iz = mul i32 %i, %z
  %s = add i32 %ixj, %iyj
  %res = add i32 %s, %iz
  %next = add i32 %i, 1
  %step = add i32 %j, 3
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %res
}
; CHECK-LABEL: @overlap(
; CHECK: [[XY:%.*]] = add i32 %y, %x
; CHECK: [[JXY:%.*]] = mul i32 %j, [[XY]]
; CHECK: [[PLUS:%.*]] = add i32 [[JXY]], %z
; CHECK: mul i32 [[PLUS]], %i

define double @contractable(double %a, double %b, double %c, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %x = fmul fast double %a, %b
  %y = fmul fast double %a, %c
  %sum = fadd fast double %x, %y
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret double %sum
}

define double @plain_fp(double %a, double %b, double %c, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %x = fmul double %a, %b
  %y = fmul double %a, %c
  %sum = fadd double %x, %y
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret double %sum
}

define double @no_contract(double %a, double %b, double %c, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %x = fmul reassoc nsz double %a, %b
  %y = fmul reassoc nsz double %a, %c
  %sum = fadd reassoc nsz double %x, %y
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret double %sum
}

define <2 x double> @vector_fp(<2 x double> %a, <2 x double> %b, <2 x double> %c, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %x = fmul reassoc nsz <2 x double> %a, %b
  %y = fmul reassoc nsz <2 x double> %a, %c
  %sum = fadd reassoc nsz <2 x double> %x, %y
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret <2 x double> %sum
}
; CHECK-LABEL: @contractable(
; CHECK-COUNT-2: fmul fast double
; CHECK: fadd fast double
; CHECK-LABEL: @plain_fp(
; CHECK-COUNT-2: fmul double
; CHECK: fadd double
; CHECK-LABEL: @no_contract(
; CHECK: [[ADD:%.*]] = fadd reassoc nsz double %c, %b
; CHECK: fmul reassoc nsz double [[ADD]], %a
; CHECK-LABEL: @vector_fp(
; CHECK: [[VADD:%.*]] = fadd reassoc nsz <2 x double> %c, %b
; CHECK: fmul reassoc nsz <2 x double> [[VADD]], %a

define i32 @nested(i32 %a, ptr %out, i32 %n) {
entry:
  br label %outer
outer:
  %j = phi i32 [ 0, %entry ], [ %jn, %latch ]
  br label %inner
inner:
  %i = phi i32 [ 0, %outer ], [ %in, %inner ]
  %aj = mul i32 %a, %j
  %ai = mul i32 %a, %i
  %sum = add i32 %aj, %ai
  %res = add i32 %sum, 16
  store volatile i32 %res, ptr %out
  %in = add nuw i32 %i, 1
  %more = icmp ult i32 %in, 8
  br i1 %more, label %inner, label %latch
latch:
  %jn = add i32 %j, 1
  %again = icmp ult i32 %jn, %n
  br i1 %again, label %outer, label %exit
exit:
  ret i32 %res
}
; CHECK-LABEL: @nested(
; CHECK: [[AJ:%.*]] = mul i32 %j, %a
; CHECK: [[AI:%.*]] = mul i32 %i, %a
; CHECK: [[INV:%.*]] = add i32 [[AJ]], 16
; CHECK: add i32 [[INV]], [[AI]]
; LICM-LABEL: @nested(
; LICM: outer:
; LICM: [[AJ:%.*]] = mul i32 %j, %a
; LICM: [[SUM:%.*]] = add i32 [[AJ]], 16
; LICM: inner:
; LICM: [[AI:%.*]] = mul i32 %i, %a
; LICM: add i32 [[SUM]], [[AI]]

define i32 @gcd_loop(i32 %x, i32 %y, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %j = phi i32 [ %x, %entry ], [ %step, %loop ]
  %a = mul i32 %i, -6
  %b = mul i32 %j, 12
  %sum = add i32 %a, %b
  %next = add i32 %i, 1
  %step = add i32 %j, %y
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %sum
}

define i32 @repeated(i32 %x, i32 %y, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %next, %loop ]
  %a = mul i32 %x, %i
  %b = mul i32 %a, %i
  %c = mul i32 %y, %i
  %d = mul i32 %c, %i
  %sum = add i32 %b, %d
  %next = add i32 %i, 1
  %more = icmp ult i32 %next, %n
  br i1 %more, label %loop, label %exit
exit:
  ret i32 %sum
}
; CHECK-LABEL: @gcd_loop(
; CHECK: [[Q:%.*]] = mul i32 %j, -2
; CHECK: [[S:%.*]] = add i32 [[Q]], %i
; CHECK: mul i32 [[S]], -6
; CHECK-LABEL: @repeated(
; CHECK: [[XY:%.*]] = add i32 %y, %x
; CHECK: [[SQ:%.*]] = mul i32 %i, %i
; CHECK: mul i32 [[SQ]], [[XY]]
