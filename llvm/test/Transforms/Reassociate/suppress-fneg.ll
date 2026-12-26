; RUN: opt -passes=reassociate -S %s | FileCheck %s --check-prefix=SPLIT
; RUN: opt -passes=reassociate -reassociate-suppress-fneg=false -S %s | FileCheck %s --check-prefix=SPLIT
; RUN: opt -passes='reassociate,reassociate' -reassociate-suppress-fneg=true -S %s | FileCheck %s --check-prefix=KEEP

define float @subtract_sum(float %x, float %y, float %z) {
; SPLIT-LABEL: define float @subtract_sum(
; SPLIT: fneg fast float
; KEEP-LABEL: define float @subtract_sum(
; KEEP-NOT: fneg
; KEEP: [[SUM:%.*]] = fadd fast float
; KEEP-NEXT: [[DIFF:%.*]] = fsub fast float %x, [[SUM]]
; KEEP-NEXT: ret float [[DIFF]]
  %sum = fadd fast float %y, %z
  %diff = fsub fast float %x, %sum
  ret float %diff
}

define i32 @integer_subtract(i32 %x, i32 %y, i32 %z) {
; KEEP-LABEL: define i32 @integer_subtract(
; KEEP: sub i32 0,
  %sum = add i32 %y, %z
  %diff = sub i32 %x, %sum
  ret i32 %diff
}
