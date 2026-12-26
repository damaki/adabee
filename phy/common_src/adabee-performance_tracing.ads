--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  This package provides tracing hooks to facilitate measuring the execution
--  time of various parts of the MAC layer.
--
--  The method used to measure and log the execution time are determined by the
--  implementation. Some methods that could be used are:
--    * sampling a cycle counter to measure the execution time and storing it
--      in memory to be read by a debugger;
--    * toggling GPIO pins to allow measurement with an external oscilloscope.

package AdaBee.Performance_Tracing
  with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State => (Monitor with External => Async_Readers),
    Initializes    => Monitor
is

   procedure Begin_MLME_SAP_Processing
   with Inline, Global => (In_Out => Monitor);

   procedure End_MLME_SAP_Processing
   with Inline, Global => (In_Out => Monitor);

   procedure Begin_MLME_FSM_Processing
   with Inline, Global => (In_Out => Monitor);

   procedure End_MLME_FSM_Processing
   with Inline, Global => (In_Out => Monitor);

end AdaBee.Performance_Tracing;
