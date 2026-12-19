--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.PHY;
with AdaBee.Time_Units;
with AdaBee.MAC.MLME.PIB;
with AdaBee.MAC.MLME.RNG;

--  Implements the unslotted CSMA-CA algorithm described in Section 6.3.2.1 of
--  IEEE 802.15.4-2024.

private package AdaBee.MAC.MLME.Unslotted_CSMA_CA
  with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State    =>
      (CSMA_CA_State with Part_Of => AdaBee.MAC.MLME.CSMA_CA_State),
    Initializes       => CSMA_CA_State,
    Initial_Condition => Current_State = Not_Started
is

   type State_Kind is (Not_Started, In_Progress);

   function Current_State return State_Kind
   with Inline, Global => (Input => CSMA_CA_State);
   --  Get the current state of the CSMA-CA algorithm

   procedure Start_CSMA_CA
   with
     Global =>
       (Input  =>
          (AdaBee.PHY.Radio_State,
           AdaBee.PHY.Radio_Clock,
           AdaBee.MAC.MLME.PIB.DB),
        In_Out => (CSMA_CA_State, AdaBee.MAC.MLME.RNG.RNG_State)),
     Post   => Current_State = In_Progress;
   --  Start a new CSMA-CA session.
   --
   --  After calling this procedure, use Next_Earliest_Transmit_Time to get
   --  the earliest time that can be used for a delayed transmit on the PHY
   --  (with CCA enabled).
   --
   --  If the CCA is successful, then there is nothing more to do.
   --  Otherwise, if the delayed transmit reported a CCA failure, then call
   --  Report_CCA_Failure to update the CSMA-CA algorithm.

   function Next_Earliest_Transmit_Time return AdaBee.Time_Units.Time
   with Global => (Input => CSMA_CA_State), Pre => Current_State = In_Progress;
   --  Get the next earliest time that the radio may attempt the next
   --  CCA check and transmission.

   procedure Report_CCA_Failure (CSMA_CA_Failed : out Boolean)
   with
     Global =>
       (Input  =>
          (AdaBee.PHY.Radio_State,
           AdaBee.PHY.Radio_Clock,
           AdaBee.MAC.MLME.PIB.DB),
        In_Out => (CSMA_CA_State, AdaBee.MAC.MLME.RNG.RNG_State)),
     Pre    => Current_State = In_Progress,
     Post   =>
       (if CSMA_CA_Failed
        then Current_State = Not_Started
        else Current_State = In_Progress);
   --  Update the CSMA-CA algorithm when the PHY reported that the channel is
   --  not idle.
   --
   --  CSMA_CA_Failed is set to True if the maximum number of attempts has been
   --  reached, in which case the CSMA-CA algorithm reports Failure.
   --
   --  If CSMA_CA_Failed is False, then the next earliest transmit time is
   --  updated and the transmitter may attempt to retry the transmission.

end AdaBee.MAC.MLME.Unslotted_CSMA_CA;
