! RUN: %flang -O3 -ffast-math -freassociate-loop-accumulator -flto=full -c %s -o %t.o -mllvm -print-before=loop-vectorize -mllvm -filter-print-funcs=sum_terms_ 2>&1 | FileCheck %s
! RUN: %flang -O3 -ffast-math -flto=full -c %s -o %t.o -mllvm -print-before=loop-vectorize -mllvm -filter-print-funcs=sum_terms_ 2>&1 | FileCheck %s --check-prefix=DISABLED
! RUN: %flang -O3 -ffast-math -freassociate-loop-accumulator -fno-reassociate-loop-accumulator -flto=full -c %s -o %t.o -mllvm -print-before=loop-vectorize -mllvm -filter-print-funcs=sum_terms_ 2>&1 | FileCheck %s --check-prefix=DISABLED
! RUN: %flang -O3 -ffast-math -fno-reassociate-loop-accumulator -freassociate-loop-accumulator -flto=full -c %s -o %t.o -mllvm -print-before=loop-vectorize -mllvm -filter-print-funcs=sum_terms_ 2>&1 | FileCheck %s
! RUN: %flang -O3 -freassociate-loop-accumulator -flto=full -c %s -o %t.o -mllvm -print-before=loop-vectorize -mllvm -filter-print-funcs=sum_terms_ 2>&1 | FileCheck %s --check-prefix=ORDERED

subroutine sum_terms(n, a, b, c, result)
  integer :: n, i
  real(8) :: a(n), b(n), c(n), result
  real(8) :: accum
  accum = 0
  do i = 1, n
    accum = accum + a(i) + b(i) + c(i)
  end do
  result = accum
end subroutine

! CHECK-LABEL: define {{.*}}@sum_terms_
! CHECK: %[[ACC:.*]] = phi double
! CHECK: %[[PAIR:reassoc.sum[^ ]*]] = fadd fast double
! CHECK: %[[SUM:reassoc.sum[^ ]*]] = fadd fast double %[[PAIR]],
! CHECK: %reassoc.acc = fadd fast double %[[SUM]], %[[ACC]]

! ORDERED-LABEL: define {{.*}}@sum_terms_
! ORDERED: %[[OLD:.*]] = phi double
! ORDERED: %[[FIRST:.*]] = fadd {{.*}}double %[[OLD]],
! ORDERED: %[[SECOND:.*]] = fadd {{.*}}double %[[FIRST]],
! ORDERED: fadd {{.*}}double %[[SECOND]],

! DISABLED-LABEL: define {{.*}}@sum_terms_
! DISABLED-NOT: reassoc.acc
