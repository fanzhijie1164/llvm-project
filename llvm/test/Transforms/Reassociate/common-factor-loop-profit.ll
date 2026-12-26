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
