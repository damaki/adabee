--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
pragma Profile (Jorvik);
pragma Partition_Elaboration_Policy (Sequential);

with System;
with AdaBee.PHY;

--  This package implements the main MLME task

package AdaBee.MAC.MLME.Task_Control
  with SPARK_Mode, Always_Terminates
is

   procedure Poke_MLME_Task
   with Global => (In_Out => AdaBee.PHY.Radio_Events);
   --  Notify the MLME task that a new request primitive is pending

   ----------------
   -- MAC Events --
   ----------------

   --  This protected object provides a mechanism to allow the upper layer task
   --  to wait until the MAC layer has sent a .confirm or .indication primitive
   --  via the MLME-SAP or MCPS-SAP.
   --
   --  The MAC layer calls Notify each time a .confirm or .indication primitive
   --  has been sent. This unblocks one task that is blocked on the Wait entry.
   --  If no task is currently waiting on Wait when Notify is called, then the
   --  next task to call Wait is unblocked immediately.
   --
   --  When the task waiting on Wait is unblocked, then it should keep polling
   --  the MLME-SAP and MCPS-SAP until all pending .confirm and .indication
   --  primitives have been consumed before calling Wait again.

   protected MAC_Events with Priority => System.Priority'Last is

      entry Wait;
      --  Wait for a MAC event to be signalled.

      procedure Notify;
      --  Notify the task currently blocked on Wait.

   private

      Signalled : Boolean := False;

   end MAC_Events;

private

   task MLME_Task
     with Priority => System.Priority'Last;

end AdaBee.MAC.MLME.Task_Control;
