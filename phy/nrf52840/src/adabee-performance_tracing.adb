--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with NRF52840;
with NRF52840.GPIO;

package body AdaBee.Performance_Tracing
  with SPARK_Mode => Off
is

   use NRF52840;
   use NRF52840.GPIO;

   -------------------------------
   -- Begin_MLME_SAP_Processing --
   -------------------------------

   procedure Begin_MLME_SAP_Processing is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**10);
   end Begin_MLME_SAP_Processing;

   -----------------------------
   -- End_MLME_SAP_Processing --
   -----------------------------

   procedure End_MLME_SAP_Processing is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**10);
   end End_MLME_SAP_Processing;

   -------------------------------
   -- Begin_MLME_FSM_Processing --
   -------------------------------

   procedure Begin_MLME_FSM_Processing is
   begin
      P1_Periph.OUTSET := (As_Array => False, Val => 2**11);
   end Begin_MLME_FSM_Processing;

   -----------------------------
   -- End_MLME_FSM_Processing --
   -----------------------------

   procedure End_MLME_FSM_Processing is
   begin
      P1_Periph.OUTCLR := (As_Array => False, Val => 2**11);
   end End_MLME_FSM_Processing;

begin
   P1_Periph.PIN_CNF_10 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.PIN_CNF_11 :=
     (DIR    => Output,
      INPUT  => Disconnect,
      PULL   => Disabled,
      DRIVE  => S0S1,
      SENSE  => Disabled,
      others => <>);

   P1_Periph.OUTCLR :=
     (As_Array => True,
      Arr      => [10 .. 11 => Clear, others => OUTCLR_PIN0_Field_Reset]);
end AdaBee.Performance_Tracing;
