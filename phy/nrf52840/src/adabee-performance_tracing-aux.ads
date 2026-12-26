--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  This package extends AdaBee.Performance_Tracing to add additional tracing
--  hooks to measure various implementation-specific parts of the nRF52840 PHY.

package AdaBee.Performance_Tracing.Aux
  with SPARK_Mode, Always_Terminates
is

   procedure Begin_Radio_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure End_Radio_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure Begin_EGU_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure End_EGU_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure Begin_RTC_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure End_RTC_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure Begin_TIMER_ISR
   with Inline, Global => (In_Out => Monitor);

   procedure End_TIMER_ISR
   with Inline, Global => (In_Out => Monitor);

end AdaBee.Performance_Tracing.Aux;
