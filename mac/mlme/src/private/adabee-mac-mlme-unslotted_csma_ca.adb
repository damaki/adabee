--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.PHY_Constants;

package body AdaBee.MAC.MLME.Unslotted_CSMA_CA
  with
    SPARK_Mode,
    Refined_State => (CSMA_CA_State => (Next_Tx_Time, NB, BE, State))
is

   subtype BE_Range is Natural range 0 .. 8;
   subtype NB_Range is Natural range 0 .. 5;

   Next_Tx_Time : AdaBee.Time_Units.Time := 0.0;
   NB           : NB_Range := 0;
   BE           : BE_Range := 0;
   State        : State_Kind := Not_Started;

   procedure Random_Delay
   with
     Global =>
       (Input  =>
          (BE,
           AdaBee.PHY.Radio_State,
           AdaBee.PHY.Radio_Clock,
           AdaBee.MAC.MLME.PIB.DB),
        In_Out => AdaBee.MAC.MLME.RNG.RNG_State,
        Output => Next_Tx_Time);

   -------------------
   -- Current_State --
   -------------------

   function Current_State return State_Kind
   is (State);

   ---------------------------------
   -- Next_Earliest_Transmit_Time --
   ---------------------------------

   function Next_Earliest_Transmit_Time return AdaBee.Time_Units.Time
   is (Next_Tx_Time);

   -------------------
   -- Start_CSMA_CA --
   -------------------

   procedure Start_CSMA_CA is
   begin
      State := In_Progress;

      NB := 0;
      BE := AdaBee.MAC.MLME.PIB.DB.MAC_Min_BE;
      Random_Delay;
   end Start_CSMA_CA;

   ------------------
   -- Random_Delay --
   ------------------

   procedure Random_Delay is
      use Interfaces;
      use type AdaBee.Time_Units.Time;
      use type AdaBee.PHY_Constants.Symbol_Count;

      subtype Symbol_Count is AdaBee.PHY_Constants.Symbol_Count;

      R    : Unsigned_32;
      Mask : Unsigned_32;

      Backoff : Symbol_Count;
   begin
      --  Delay for random(2**BE - 1) unit backoff periods

      Mask := Shift_Left (1, BE) - 1;
      AdaBee.MAC.MLME.RNG.Get_Random_U32 (R);
      Backoff :=
        Symbol_Count (R and Mask)
        * AdaBee.MAC.MLME.PIB.DB.MAC_Unit_Backoff_Period;

      AdaBee.PHY.Read_Clock (Next_Tx_Time);

      Next_Tx_Time := Next_Tx_Time + AdaBee.PHY.Symbols_Duration (Backoff);
   end Random_Delay;

   ------------------------
   -- Report_CCA_Failure --
   ------------------------

   procedure Report_CCA_Failure (CSMA_CA_Failed : out Boolean) is
   begin
      CSMA_CA_Failed := NB + 1 > AdaBee.MAC.MLME.PIB.DB.MAC_Max_CSMA_Backoffs;

      if CSMA_CA_Failed then
         State := Not_Started;
      else
         NB := NB + 1;
         BE := Natural'Min (BE + 1, AdaBee.MAC.MLME.PIB.DB.MAC_Max_BE);

         Random_Delay;
      end if;
   end Report_CCA_Failure;

end AdaBee.MAC.MLME.Unslotted_CSMA_CA;
