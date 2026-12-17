--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
pragma SPARK_Mode (On);

with Ada.Text_IO;
with Interfaces; use Interfaces;
with System;

with AdaBee.MAC.Frames.Headers;
with AdaBee.MAC.MLME;
with AdaBee.MAC.MLME.SAP.Requests;
with AdaBee.MAC.MLME.SAP.Wait_For_Confirm;

--  This example demonstrates performing a passive scan on the nRF52840
--  using the MLME-SCAN service.
--
--  A passive scan enables the radio receiver on the specified channel(s) for
--  the specified amount of time, and records all beacon frames received during
--  the scan period.
--
--  The program performs the following sequence in a loop:
--   1. Allocate a new transaction from the MLME-SAP.
--   2. Write an MLME-SCAN.request primitive and send it to the MLME-SAP.
--   3. Wait for the response from the MLME
--   4. Print the contents of the MLME-SCAN.confirm primitive via Ada.Text_IO

procedure Passive_Scan_nRF52840 with Priority => System.Priority'First is
   use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;
   use all type AdaBee.MAC.MLME.SAP.MLME_Request_Kind;
   use all type AdaBee.MAC.MLME.SAP.MLME_Confirm_Kind;
   use all type AdaBee.MAC.MLME.SAP.Scan_Type_Kind;
   use all type AdaBee.MAC.MLME.SAP.Beacon_Type_Kind;

   package MLME_SAP renames AdaBee.MAC.MLME.SAP.Requests;

   function Is_Passive_Scan_Req
     (Request : AdaBee.MAC.MLME.SAP.MLME_Request_Type) return Boolean
   is (Request.Kind = MLME_SCAN_Req and then Request.SCAN.Scan_Type = Passive)
   with Ghost;

   Req_Handle  : MLME_SAP.Request_Handle;
   Cfm_Promise : MLME_SAP.Confirm_Promise;
   Cfm_Handle  : MLME_SAP.Confirm_Handle;

   Scan_Number : Unsigned_32 := 0;

begin

   loop
      pragma Loop_Invariant (MLME_SAP.Is_Null (Req_Handle));
      pragma Loop_Invariant (MLME_SAP.Is_Null (Cfm_Promise));
      pragma Loop_Invariant (MLME_SAP.Is_Null (Cfm_Handle));

      Ada.Text_IO.Put ("Starting scan");
      Ada.Text_IO.Put_Line (Scan_Number'Image);

      --  Allocate a new request

      MLME_SAP.Try_Allocate_Request (Req_Handle);

      if MLME_SAP.Is_Null (Req_Handle) then
         Ada.Text_IO.Put_Line ("Failed to allocate transaction");

      else
         --  Build and send an MLME-SCAN.request primitive

         declare
            procedure Build_MLME_SCAN_Req
              (Request : out AdaBee.MAC.MLME.SAP.MLME_Request_Type)
            with
              Pre  => not Request'Constrained,
              Post => Is_Passive_Scan_Req (Request)
            is
            begin
               Request :=
                 (Kind => MLME_SCAN_Req,
                  SCAN =>
                    (Scan_Type     => Passive,
                     Scan_Channels => [11 | 26 => True, others => False],
                     Scan_Duration => 625_000
                     --  625 ksym = 10 seconds per channel
                    ));
            end Build_MLME_SCAN_Req;

            procedure Build_Request is new
              MLME_SAP.Initialize_Request
                (Initialize    => Build_MLME_SCAN_Req,
                 Postcondition => Is_Passive_Scan_Req);
         begin
            Build_Request (Req_Handle);
            MLME_SAP.Send_Request (Req_Handle, Cfm_Promise);
         end;

         AdaBee.MAC.MLME.SAP.Wait_For_Confirm (Cfm_Handle, Cfm_Promise);

         --  Read and print the MLME-SCAN.confirm results

         declare
            SCAN_Cfm :
              constant not null access constant
                AdaBee.MAC.MLME.SAP.MLME_Confirm_Type :=
                MLME_SAP.Confirm_Reference (Cfm_Handle);
         begin
            pragma Assert (SCAN_Cfm.all.Kind = MLME_SCAN_Cfm);
            pragma Assert (SCAN_Cfm.all.SCAN.Scan_Type = Passive);
            pragma
              Assert
                (not AdaBee.MAC.MLME.SAP.Request_Requires_Cleanup
                       (MLME_SAP.Request_Reference (Cfm_Handle).all));

            Ada.Text_IO.Put_Line ("Received MLME-SCAN.confirm:");

            Ada.Text_IO.Put ("    Scan_Type: ");
            Ada.Text_IO.Put_Line (SCAN_Cfm.all.SCAN.Scan_Type'Image);

            Ada.Text_IO.Put ("    Status: ");
            Ada.Text_IO.Put_Line (SCAN_Cfm.all.SCAN.Status'Image);

            Ada.Text_IO.Put ("    Nb_PAN_Descriptors:");
            Ada.Text_IO.Put_Line (SCAN_Cfm.all.SCAN.Nb_PAN_Descriptors'Image);

            Ada.Text_IO.Put_Line ("    PAN Descriptor List:");

            for Desc of
              SCAN_Cfm.all.SCAN.PAN_Descriptor_List
                (1 .. SCAN_Cfm.all.SCAN.Nb_PAN_Descriptors)
            loop
               Ada.Text_IO.Put_Line ("      PAN Descriptor:");

               Ada.Text_IO.Put ("        Beacon_Type: ");
               Ada.Text_IO.Put_Line (Desc.Beacon_Type'Image);

               Ada.Text_IO.Put ("        Coord_PAN_ID:");
               Ada.Text_IO.Put_Line (Desc.Coord_PAN_ID'Image);

               Ada.Text_IO.Put ("        Coord_Address:");
               case Desc.Coord_Address.Mode is
                  when Not_Present =>
                     Ada.Text_IO.Put_Line (" (none)");

                  when Short       =>
                     Ada.Text_IO.Put (Desc.Coord_Address.Short_Address'Image);
                     Ada.Text_IO.Put_Line (" (short)");

                  when Extended    =>
                     Ada.Text_IO.Put
                       (Desc.Coord_Address.Extended_Address'Image);
                     Ada.Text_IO.Put_Line (" (extended)");
               end case;

               Ada.Text_IO.Put ("        Channel_Number:");
               Ada.Text_IO.Put_Line (Desc.Channel_Number'Image);

               Ada.Text_IO.Put ("        Link_Quality:");
               Ada.Text_IO.Put_Line (Desc.Link_Quality'Image);

               Ada.Text_IO.Put ("        RSSI: ");
               Ada.Text_IO.Put_Line (Desc.RSSI'Image);

               Ada.Text_IO.Put ("        Timestamp:");
               Ada.Text_IO.Put_Line (Desc.Timestamp'Image);

               Ada.Text_IO.Put ("        Security_Status:");
               Ada.Text_IO.Put_Line (Desc.Security_Status'Image);

               if Desc.Beacon_Type = Beacon then
                  Ada.Text_IO.Put_Line ("        Superframe_Spec:");

                  Ada.Text_IO.Put ("          Beacon_Order:");
                  Ada.Text_IO.Put_Line
                    (Desc.Superframe_Spec.Beacon_Order'Image);

                  Ada.Text_IO.Put ("          Superframe_Order:");
                  Ada.Text_IO.Put_Line
                    (Desc.Superframe_Spec.Superframe_Order'Image);

                  Ada.Text_IO.Put ("          Final_CAP_Slot:");
                  Ada.Text_IO.Put_Line
                    (Desc.Superframe_Spec.Final_CAP_Slot'Image);

                  Ada.Text_IO.Put ("          BLE: ");
                  Ada.Text_IO.Put_Line (Desc.Superframe_Spec.BLE'Image);

                  Ada.Text_IO.Put ("          PAN_Coordinator: ");
                  Ada.Text_IO.Put_Line
                    (Desc.Superframe_Spec.PAN_Coordinator'Image);

                  Ada.Text_IO.Put ("          Association_Permit:");
                  Ada.Text_IO.Put_Line
                    (Desc.Superframe_Spec.Association_Permit'Image);

                  Ada.Text_IO.Put ("        GTS_Permit: ");
                  Ada.Text_IO.Put_Line (Desc.GTS_Permit'Image);
               end if;
            end loop;
         end;

         --  Complete the MLME-SAP transaction

         MLME_SAP.Release (Cfm_Handle);
      end if;

      Scan_Number := Scan_Number + 1;
   end loop;

end Passive_Scan_nRF52840;
