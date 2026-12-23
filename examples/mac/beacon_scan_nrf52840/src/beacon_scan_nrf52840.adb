--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
pragma SPARK_Mode (On);

with Ada.Text_IO;
with Interfaces; use Interfaces;
with System;

with AdaBee.MAC;
with AdaBee.MAC.MLME;
with AdaBee.MAC.MLME.SAP.Requests;
with AdaBee.MAC.MLME.SAP.Indications;
with AdaBee.MAC.MLME.SAP.MLME_SET;
with AdaBee.MAC.MLME.Task_Control;
with AdaBee.PHY;

with Scan_Output;

--  This example demonstrates performing a passive or active scan on the
--  nRF52840 using the MLME-SCAN service.
--
--  A passive scan enables the radio receiver on the specified channel(s) for
--  the specified amount of time, and records all beacon frames received during
--  the scan period.
--
--  An active scan transmits a Beacon Request command on the channel, then
--  enables the radio receiver on the specified channel(s) for the specified
--  amount of time and records all beacon frames received during the scan
--  period.
--
--  Information about received beacons is recorded in either the
--  MLME-SCAN.confirm primitive (if the beacon has no payload), or in separate
--  MLME-BEACON-NOTIFY.indication primitives (if the beacon has payload).
--
--  The program performs the following sequence in a loop:
--   1. Allocate a new transaction from the MLME-SAP.
--   2. Write an MLME-SCAN.request primitive and send it to the MLME-SAP.
--   3. Wait for the response from the MLME
--   4. Print the contents of the MLME-SCAN.confirm primitive via Ada.Text_IO

procedure Beacon_Scan_nRF52840 with Priority => System.Priority'First is
   use type AdaBee.MAC.MLME.SAP.MLME_Compound_Request_Kind;
   use all type AdaBee.MAC.MLME.SAP.MLME_Request_Kind;
   use all type AdaBee.MAC.MLME.SAP.Scan_Type_Kind;
   use all type AdaBee.MAC.MLME.SAP.PIB_Attribute_Kind;

   package MLME_SAP renames AdaBee.MAC.MLME.SAP;

   Demo_Scan_Type : constant AdaBee.MAC.MLME.SAP.Scan_Type_Kind := Active;
   --  The type of scan to perform in this demo.
   --
   --  Change this value to Passive to perform a passive scan instead.

   function Is_Scan_Req
     (Request : AdaBee.MAC.MLME.SAP.MLME_Request_Type) return Boolean
   is (Request.Kind = MLME_SCAN_Req
       and then Request.SCAN.Scan_Type = Demo_Scan_Type)
   with Ghost;
   --  Returns True if the given MLME request contains a MLME-SCAN.request
   --  with the Scan_Type equal to the Demo_Scan_Type constant.

   Req_Handle  : MLME_SAP.Requests.Request_Handle;
   Cfm_Promise : MLME_SAP.Requests.Confirm_Promise;
   Cfm_Handle  : MLME_SAP.Requests.Confirm_Handle;

   Scan_Number : Unsigned_32 := 0;

   Unused : AdaBee.MAC.Status_Code;

begin

   --  First, configure the phyCcaMode PIB attribute to use CCA mode 1
   --  (energy above threshold).
   --
   --  This makes the MAC layer check that the RF channel is idle before
   --  transmitting the Beacon Request command. If the channel is busy, then
   --  the MAC layer will back off and retry using the CSMA-CA algorithm.

   AdaBee.MAC.MLME.SAP.MLME_SET
     (Request =>
        (PIB_Attribute => PHY_CCA_Mode,
         CCA_Mode      => AdaBee.PHY.Energy_Above_Threshold),
      Status  => Unused);

   --  Repeatedly perform scans.
   --
   --  Each loop iteration performs two steps:
   --   1. Send a MLME-SCAN.request primitive to initiate a scan in the MLME
   --   2. Wait for responses from the MAC layer (MLME-BEACON-NOTIFY.indication
   --      or MLME-SCAN.confirm primitives), and print the information about
   --      the received beacons.
   --   3. The scan is completed when the MLME-SCAN.confirm is received.

   loop
      pragma Loop_Invariant (MLME_SAP.Requests.Is_Null (Req_Handle));
      pragma Loop_Invariant (MLME_SAP.Requests.Is_Null (Cfm_Promise));
      pragma Loop_Invariant (MLME_SAP.Requests.Is_Null (Cfm_Handle));

      Ada.Text_IO.Put ("Starting scan");
      Ada.Text_IO.Put_Line (Scan_Number'Image);

      --  Allocate a new request

      MLME_SAP.Requests.Try_Allocate_Request (Req_Handle);

      if MLME_SAP.Requests.Is_Null (Req_Handle) then
         Ada.Text_IO.Put_Line ("Failed to allocate transaction");

      else
         --  Build and send an MLME-SCAN.request primitive

         declare
            procedure Build_MLME_SCAN_Req
              (Request : out AdaBee.MAC.MLME.SAP.MLME_Request_Type)
            with Pre => not Request'Constrained, Post => Is_Scan_Req (Request)
            is
            begin
               Request :=
                 (Kind => MLME_SCAN_Req,
                  SCAN =>
                    (Scan_Type     => Demo_Scan_Type,
                     Scan_Channels => [11 .. 26 => True, others => False],
                     Scan_Duration => 61_680 --  ~506 ms per channel
                    ));
            end Build_MLME_SCAN_Req;

            procedure Build_Request is new
              MLME_SAP.Requests.Initialize_Request
                (Initialize    => Build_MLME_SCAN_Req,
                 Postcondition => Is_Scan_Req);
         begin
            Build_Request (Req_Handle);
            MLME_SAP.Requests.Send_Request (Req_Handle, Cfm_Promise);
         end;

         --  Process MAC events until the scan is complete

         Event_Loop : loop
            pragma
              Loop_Invariant (not MLME_SAP.Requests.Is_Null (Cfm_Promise));
            pragma Loop_Invariant (MLME_SAP.Requests.Is_Null (Cfm_Handle));
            pragma
              Loop_Invariant
                (MLME_SAP.Requests.Request_Kind (Cfm_Promise)
                 = (Kind => MLME_SCAN_Req, Scan_Type => Demo_Scan_Type));

            AdaBee.MAC.MLME.Task_Control.MAC_Events.Wait;

            --  Process any MLME-BEACON-NOTIFY.indication primitives until
            --  there are no more remaining.

            Indication_Loop : loop
               declare
                  Ind_Handle : MLME_SAP.Indications.Service_Handle;
               begin
                  MLME_SAP.Indications.Try_Get_Next_Indication (Ind_Handle);

                  exit Indication_Loop when
                    MLME_SAP.Indications.Is_Null (Ind_Handle);

                  Ada.Text_IO.Put_Line
                    ("Received MLME-BEACON-NOTIFY.indication");

                  Scan_Output.Print_PAN_Descriptor
                    (PAN_Descriptor =>
                       MLME_SAP.Indications.Indication_Reference
                         (Ind_Handle).all
                         .BEACON_NOTIFY
                         .PAN_Descriptor,
                     Indent         => "    ");

                  MLME_SAP.Indications.Release (Ind_Handle);

                  pragma Unreferenced (Ind_Handle);
               end;
            end loop Indication_Loop;

            MLME_SAP.Requests.Try_Get_Confirm (Cfm_Handle, Cfm_Promise);

            --  Check for an MLME-SCAN.confirm to indicate that the scan is
            --  complete.

            if not MLME_SAP.Requests.Is_Null (Cfm_Handle) then
               Ada.Text_IO.Put_Line ("Received MLME-SCAN.confirm");

               Scan_Output.Print_SCAN_Cfm
                 (Confirm =>
                    MLME_SAP.Requests.Confirm_Reference (Cfm_Handle).all,
                  Indent  => "    ");

               MLME_SAP.Requests.Release (Cfm_Handle);
            end if;

            exit Event_Loop when MLME_SAP.Requests.Is_Null (Cfm_Promise);

         end loop Event_Loop;
      end if;

      Scan_Number := Scan_Number + 1;

      --  Short delay between scans to avoid transmitting too many beacon
      --  requests too quickly.

      delay 30.0;
   end loop;

end Beacon_Scan_nRF52840;
