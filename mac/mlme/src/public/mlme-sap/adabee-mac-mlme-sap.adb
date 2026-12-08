--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
package body AdaBee.MAC.MLME.SAP
  with SPARK_Mode, Refined_State => (Confirm_Monitors => Monitors)
is

   ----------------------------
   -- Notify_Confirm_Pending --
   ----------------------------

   procedure Notify_Confirm_Pending (TID : Transaction_ID_Range) is
   begin
      Monitors (TID).Notify;
      AdaBee.MAC.MLME.Task_Control.MAC_Events.Notify;
   end Notify_Confirm_Pending;

   -----------------------------
   -- Notify_Response_Pending --
   -----------------------------

   procedure Notify_Response_Pending (TID : Positive) is
      pragma Unreferenced (TID);
   begin
      AdaBee.MAC.MLME.Task_Control.Poke_MLME_Task;
   end Notify_Response_Pending;

   -------------
   -- Monitor --
   -------------

   protected body Monitor is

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

      -----------
      -- Clear --
      -----------

      procedure Clear is
      begin
         Signalled := False;
      end Clear;

   end Monitor;

end AdaBee.MAC.MLME.SAP;
