--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
with AdaBee.MAC.MLME.SAP;

--  This package handles printing information about received beacons during
--  a scan.

package Scan_Output
  with SPARK_Mode, Always_Terminates
is

   use all type AdaBee.MAC.MLME.SAP.MLME_Confirm_Kind;
   use all type AdaBee.MAC.MLME.SAP.Scan_Type_Kind;

   procedure Print_SCAN_Cfm
     (Confirm : AdaBee.MAC.MLME.SAP.MLME_Confirm_Type; Indent : String)
   with
     Pre =>
       Confirm.Kind = MLME_SCAN_Cfm
       and then Confirm.SCAN.Scan_Type in Passive | Active | Enhanced_Active
       and then Indent'First = 1
       and then Indent'Length <= Natural'Last - 4;
   --  Print the information in a MLME-SCAN.confirm primitive.

   procedure Print_Basic_PAN_Descriptor
     (PAN_Descriptor : AdaBee.MAC.MLME.SAP.Basic_PAN_Descriptor_Type;
      Indent         : String);
   --  Print the information in an object of type Basic_PAN_Descriptor_Type

   procedure Print_PAN_Descriptor
     (PAN_Descriptor : AdaBee.MAC.MLME.SAP.PAN_Descriptor_Type;
      Indent         : String)
   with Pre => AdaBee.MAC.MLME.SAP.Is_Valid_PAN_Descriptor (PAN_Descriptor);
   --  Print the information in an object of type PAN_Descriptor_Type

end Scan_Output;
