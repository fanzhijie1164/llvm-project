; RUN: opt -passes='default<O3>' -debug-pass-manager -disable-output %s 2>&1 | FileCheck %s --check-prefix=ONCE
; RUN: opt -passes='default<O3>' -enable-customized-pipeline=true -debug-pass-manager -disable-output %s 2>&1 | FileCheck %s --check-prefix=TWICE
; RUN: opt -passes='default<O3>' -enable-customized-pipeline=true -print-after=reassociate -filter-print-funcs=shared_products -disable-output %s 2>&1 | FileCheck %s --check-prefix=SHARED

; ONCE: Running pass: ReassociatePass on f
; ONCE-NOT: Running pass: ReassociatePass on f
; TWICE-COUNT-2: Running pass: ReassociatePass on f
; TWICE-NOT: Running pass: ReassociatePass on f

define float @f(float %a, float %b, float %c) {
  %sum = fadd fast float %a, %b
  %result = fsub fast float %sum, %c
  ret float %result
}

; The first reassociation may expose negations. After InstCombine restores
; the subtraction, the second pass should preserve the sum of shared products.
; SHARED-LABEL: IR Dump After ReassociatePass on shared_products
; SHARED: fneg fast float
; SHARED-LABEL: IR Dump After ReassociatePass on shared_products
; SHARED-NOT: fneg
; SHARED: fsub fast float
; SHARED-NOT: fneg
define void @shared_products(ptr noalias %dst, ptr noalias %other,
                             float %a, float %b, float %c, float %d,
                             float %e, float %f) {
  %old = load float, ptr %dst, align 4
  %x = fmul fast float %a, %b
  %y = fmul fast float %c, %d
  %z = fmul fast float %e, %f
  store float %x, ptr %other, align 4
  %p1 = getelementptr float, ptr %other, i64 1
  store float %y, ptr %p1, align 4
  %p2 = getelementptr float, ptr %other, i64 2
  store float %z, ptr %p2, align 4
  %s1 = fadd fast float %x, %y
  %s2 = fadd fast float %s1, %z
  %result = fsub fast float %old, %s2
  store float %result, ptr %dst, align 4
  ret void
}
