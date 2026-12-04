--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

--  Operations for reading, inserting, and removing entries from the
--  secDeviceList PIB attribute.

private package AdaBee.MAC.MLME.PIB.Device_List_Operations
  with SPARK_Mode, Always_Terminates
is

   use all type AdaBee.MAC.MLME.SAP.PIB_Attribute_Kind;
   use all type AdaBee.MAC.MLME.SAP.List_Operation_Kind;

   procedure Process_SET_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Device_List
       and then SAP.Is_Valid_SET_Req (Request),
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Process an MLME-SET request for the secDeviceList PIB attribute

   procedure Process_GET_Sec_Device_List
     (Request : SAP.MLME_GET_Req_Type; Confirm : out SAP.MLME_GET_Cfm_Type)
   with
     Global => (Input => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Device_List
       and then not Confirm'Constrained,
     Post   => SAP.Is_Valid_GET_Cfm (Request, Confirm);
   --  Process an MLME-GET request for the secDeviceList PIB attribute

private

   procedure Insert_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Device_List
       and then Request.Device_List_Op.Operation = Insert
       and then SAP.Is_Valid_SET_Req (Request),
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Insert a new device into the secDeviceList PIB attribute

   procedure Remove_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Device_List
       and then Request.Device_List_Op.Operation = Remove,
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Lookup and remove a device from the secDeviceList PIB attribute

end AdaBee.MAC.MLME.PIB.Device_List_Operations;
