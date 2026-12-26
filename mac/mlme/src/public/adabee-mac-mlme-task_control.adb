--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with AdaBee.MAC.MLME.MLME_FSM;
with AdaBee.MAC.MLME.SAP.Requests;
with AdaBee.MAC.MLME.RNG;
with AdaBee.MAC.MLME.PIB;
with AdaBee.Performance_Tracing;

package body AdaBee.MAC.MLME.Task_Control
  with SPARK_Mode
is

   use all type AdaBee.PHY.State_Kind;

   procedure Turn_Off_PHY
   with
     Inline,
     Always_Terminates => False,
     Global            =>
       (In_Out =>
          (AdaBee.PHY.Radio_Device,
           AdaBee.PHY.Radio_Events,
           AdaBee.PHY.Radio_Clock,
           AdaBee.PHY.Radio_State)),
     Post              => AdaBee.PHY.Current_State = Off;
   --  Move the PHY into the Off state.
   --
   --  This cancels any radio operation that is currently in progress.

   ----------------
   -- MAC_Events --
   ----------------

   protected body MAC_Events is

      ----------
      -- Wait --
      ----------

      entry Wait when Signalled is
      begin
         Signalled := False;
      end Wait;

      ------------
      -- Notify --
      ------------

      procedure Notify is
      begin
         Signalled := True;
      end Notify;

   end MAC_Events;

   --------------------
   -- Poke_MLME_Task --
   --------------------

   procedure Poke_MLME_Task is
   begin
      AdaBee.PHY.Send_User_Event;
   end Poke_MLME_Task;

   ---------------
   -- MLME_Task --
   ---------------

   --  The MLME task is responsible for driving the MLME state machines by
   --  waiting for and dispatching events to the appropriate entities.
   --
   --  Events are either:
   --    * A new request or response is received via the MLME-SAP; or
   --    * A PHY event was generated.
   --
   --  Note that the MLME-SAP event is signalled via the `User_Event` event
   --  flag in the PHY.

   task body MLME_Task is
      use all type AdaBee.MAC.MLME.SAP.MLME_Request_Kind;
      use all type AdaBee.PHY.Event_Kind;

      Any_Event_Filter : constant AdaBee.PHY.Event_Flags_Array :=
        [others => True];

      MLME_Machine : MLME_FSM.Machine;
      PHY_Events   : AdaBee.PHY.Event_Flags_Array;
      Handle       : AdaBee.MAC.MLME.SAP.Requests.Service_Handle;

      Is_Operation_Complete_Event_Set : Boolean;

   begin
      pragma Assert (for some E of Any_Event_Filter => E);

      --  Ensure that the PHY is off.
      --
      --  The initial condition of AdaBee.PHY states that the PHY is off,
      --  but there's no way to prove that on entry to this task. We instead
      --  ensure that the PHY is turned off for whatever state it starts in.

      Turn_Off_PHY;

      AdaBee.MAC.MLME.RNG.Initialize;

      --  Process PHY events and SAP requests

      Task_Loop : loop
         pragma
           Loop_Invariant (MLME_FSM.Valid_PHY_Active_State (MLME_Machine));

         pragma Loop_Invariant (SAP.Requests.Is_Null (Handle));

         --  Block until an event is signalled

         AdaBee.PHY.Wait_For_Events
           (Events => PHY_Events, Filter => Any_Event_Filter);

         --  Keep processing events until there is nothing left to do

         Event_Processing_Loop : loop
            pragma
              Loop_Invariant
                (if PHY_Events (Operation_Complete)
                 then
                   MLME_FSM.Valid_PHY_Operation_Complete_State (MLME_Machine)
                 else MLME_FSM.Valid_PHY_Active_State (MLME_Machine));

            pragma Loop_Invariant (SAP.Requests.Is_Null (Handle));

            --  The Operation_Complete event is the highest priority and takes
            --  precedence over anything else to ensure that critical on-air
            --  activities (e.g. ack transmission) are performed within their
            --  deadlines.

            if PHY_Events (Operation_Complete) then
               PHY_Events (Operation_Complete) := False;

               Performance_Tracing.Begin_MLME_FSM_Processing;
               MLME_FSM.Notify_PHY_Operation_Complete (MLME_Machine);
               Performance_Tracing.End_MLME_FSM_Processing;

            else

               --  Operation_Complete in PHY_Events is set only during the
               --  first loop iteration. For subsequent iterations, we poll
               --  the Operation_Complete flag manually to avoid blocking.

               MLME_FSM.Check_PHY_Operation_Complete (MLME_Machine);

               --  Process one MLME-SAP request

               PHY_Events (User_Event) := False;

               Performance_Tracing.Begin_MLME_SAP_Processing;

               SAP.Requests.Try_Get_Next_Request (Handle);

               if not SAP.Requests.Is_Null (Handle) then
                  case SAP.Requests.Request_Reference (Handle).Kind is
                     when MLME_SCAN_Req  =>
                        AdaBee.MAC.MLME.MLME_FSM.Notify_SCAN_Req
                          (MLME_Machine, Handle);

                     when MLME_RESET_Req =>
                        AdaBee.MAC.MLME.MLME_FSM.Notify_RESET_Req
                          (MLME_Machine, Handle);

                     when MLME_SET_Req   =>
                        AdaBee.MAC.MLME.PIB.SET_Request (Handle);

                     when MLME_GET_Req   =>
                        AdaBee.MAC.MLME.PIB.GET_Request (Handle);
                  end case;
                  Performance_Tracing.End_MLME_SAP_Processing;
               else
                  Performance_Tracing.End_MLME_SAP_Processing;
                  exit Event_Processing_Loop;
               end if;
            end if;
         end loop Event_Processing_Loop;
      end loop Task_Loop;
   end MLME_Task;

   ------------------
   -- Turn_Off_PHY --
   ------------------

   procedure Turn_Off_PHY is
   begin
      case AdaBee.PHY.Current_State is
         when Off               =>
            null;

         when Sleeping          =>
            AdaBee.PHY.Turn_Off;

         when Exiting_Sleep     =>
            AdaBee.PHY.Wait_For_Event (AdaBee.PHY.Operation_Complete);
            AdaBee.PHY.Enter_Sleep;
            AdaBee.PHY.Turn_Off;

         when Idle              =>
            AdaBee.PHY.Enter_Sleep;
            AdaBee.PHY.Turn_Off;

         when Transmitting
            | Tx_Complete
            | Receiving
            | Rx_Complete
            | ED_Scan_Active
            | ED_Scan_Complete
            | CCA_Scan_Active
            | CCA_Scan_Complete =>
            AdaBee.PHY.Go_Idle;
            AdaBee.PHY.Enter_Sleep;
            AdaBee.PHY.Turn_Off;
      end case;
   end Turn_Off_PHY;

end AdaBee.MAC.MLME.Task_Control;
