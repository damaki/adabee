--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.Performance_Tracing;

package body AdaBee.MAC.MLME.MLME_FSM
  with SPARK_Mode
is

   ---------------------
   -- Notify_SCAN_Req --
   ---------------------

   procedure Notify_SCAN_Req
     (FSM    : in out Machine;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle) is
   begin
      Scan_FSM.Notify_SCAN_Req (FSM.Scan_Machine, Handle);

      if FSM.State = Idle
        and then Scan_FSM.Current_State (FSM.Scan_Machine) = Scan_Pending
      then
         FSM.State := Exiting_Sleep;

         if AdaBee.PHY.Current_State = Off then
            AdaBee.PHY.Turn_On;
         end if;

         AdaBee.PHY.Exit_Sleep;
      end if;
   end Notify_SCAN_Req;

   ----------------------
   -- Notify_RESET_Req --
   ----------------------

   procedure Notify_RESET_Req
     (FSM    : in out Machine;
      Handle : in out AdaBee.MAC.MLME.SAP.Requests.Service_Handle)
   is
      function Is_RESET_Req (Request : SAP.MLME_Request_Type) return Boolean
      is (Request.Kind = MLME_RESET_Req)
      with Ghost;

      procedure Write_RESET_Cfm
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      with
        Pre  => Is_RESET_Req (Request) and then not Confirm'Constrained,
        Post => SAP.Valid_Confirm (Request, Confirm)
      is
      begin
         Confirm := (Kind => SAP.MLME_RESET_Cfm, RESET => (Status => Success));
      end Write_RESET_Cfm;

      procedure Write_RESET_Cfm is new
        SAP.Requests.Initialize_Confirm
          (Initialize    => Write_RESET_Cfm,
           Precondition  => Is_RESET_Req,
           Postcondition => SAP.Valid_Confirm);

   begin
      case FSM.State is
         when Idle          =>
            null;

         when Exiting_Sleep =>
            Scan_FSM.Cancel_Scan (FSM.Scan_Machine);

            AdaBee.PHY.Wait_For_Event (AdaBee.PHY.Operation_Complete);
            AdaBee.PHY.Enter_Sleep;

         when Scan_Active   =>
            Scan_FSM.Cancel_Scan (FSM.Scan_Machine);

            AdaBee.PHY.Enter_Sleep;

      end case;

      FSM.State := Idle;

      if SAP.Requests.Request_Reference (Handle).all.RESET.Set_Default_PIB then
         AdaBee.MAC.MLME.PIB.Reset;
      end if;

      Write_RESET_Cfm (Handle);
      SAP.Requests.Send_Confirm (Handle);
   end Notify_RESET_Req;

   -----------------------------------
   -- Notify_PHY_Operation_Complete --
   -----------------------------------

   procedure Notify_PHY_Operation_Complete (FSM : in out Machine) is
   begin
      case FSM.State is
         when Idle          =>
            pragma Assert (False); --  Unreachable

         when Exiting_Sleep =>
            FSM.State := Scan_Active;
            Scan_FSM.Begin_Scan (FSM.Scan_Machine);

            --  Power down the PHY when the scan has completed.

            if Scan_FSM.Current_State (FSM.Scan_Machine) = Idle then
               FSM.State := Idle;
               AdaBee.PHY.Enter_Sleep;
            end if;

         when Scan_Active   =>
            Scan_FSM.Notify_PHY_Operation_Complete (FSM.Scan_Machine);

            --  Power down the PHY when the scan has completed.

            if Scan_FSM.Current_State (FSM.Scan_Machine) = Idle then
               FSM.State := Idle;
               AdaBee.PHY.Enter_Sleep;
            end if;
      end case;

   end Notify_PHY_Operation_Complete;

   ----------------------------------
   -- Check_PHY_Operation_Complete --
   ----------------------------------

   procedure Check_PHY_Operation_Complete (FSM : in out Machine) is
      Is_Operation_Complete : Boolean;
   begin
      loop
         pragma Loop_Invariant (Valid_PHY_Active_State (FSM));

         Is_Operation_Complete :=
           AdaBee.PHY.Is_Event_Set (AdaBee.PHY.Operation_Complete);

         exit when not Is_Operation_Complete;

         AdaBee.PHY.Wait_For_Event (AdaBee.PHY.Operation_Complete);

         AdaBee.Performance_Tracing.Begin_MLME_FSM_Processing;
         Notify_PHY_Operation_Complete (FSM);
         AdaBee.Performance_Tracing.End_MLME_FSM_Processing;
      end loop;
   end Check_PHY_Operation_Complete;

end AdaBee.MAC.MLME.MLME_FSM;
