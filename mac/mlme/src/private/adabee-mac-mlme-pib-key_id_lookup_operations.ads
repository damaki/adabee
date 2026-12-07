--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with AdaBee.Crypto;

--  Operations for reading, inserting, and removing entries from the
--  secKeyIdLookupList PIB attribute.

private package AdaBee.MAC.MLME.PIB.Key_ID_Lookup_Operations
  with SPARK_Mode, Always_Terminates
is

   use type AdaBee.MAC.MLME.Security_Types.Key_ID_Lookup_Descriptor;
   use all type AdaBee.MAC.MLME.SAP.PIB_Attribute_Kind;
   use all type AdaBee.MAC.MLME.SAP.List_Operation_Kind;

   procedure Process_SET_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => (PIB.Sec_DB, AdaBee.Crypto.Crypto_Engine)),
     Pre    =>
       Request.PIB_Attribute = Sec_Key_ID_Lookup_List
       and then SAP.Is_Valid_SET_Req (Request),
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Process an MLME-SET request for the secKeyIdLookupList PIB attribute

   procedure Process_GET_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_GET_Req_Type; Confirm : out SAP.MLME_GET_Cfm_Type)
   with
     Global => (Input => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Key_ID_Lookup_List
       and then not Confirm'Constrained,
     Post   => SAP.Is_Valid_GET_Cfm (Request, Confirm);
   --  Process an MLME-GET request for the secKeyIdLookupList PIB attribute

private

   procedure Insert_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => (PIB.Sec_DB, AdaBee.Crypto.Crypto_Engine)),
     Pre    =>
       Request.PIB_Attribute = Sec_Key_ID_Lookup_List
       and then Request.Key_ID_Lookup_List_Op.Operation = Insert
       and then SAP.Is_Valid_SET_Req (Request),
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Insert a new key ID lookup descriptor into the secKeyIdLookupList
   --  PIB attribute.

   procedure Remove_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   with
     Global => (In_Out => PIB.Sec_DB),
     Pre    =>
       Request.PIB_Attribute = Sec_Key_ID_Lookup_List
       and then Request.Key_ID_Lookup_List_Op.Operation = Remove,
     Post   => SAP.Is_Valid_SET_Cfm (Request, Confirm);
   --  Remove a key ID lookup descriptor from the secKeyIdLookupList PIB
   --  attribute.

   procedure Install_Key_And_Set_Descriptor
     (Source : Security_Types.Key_ID_Lookup_Descriptor;
      Target : in out Security_Types.Key_ID_Lookup_Descriptor;
      Status : in out Status_Code)
   with
     Global => (In_Out => AdaBee.Crypto.Crypto_Engine),
     Pre    => Status = Success and then not Target'Constrained,
     Post   =>
       --  Descriptors that do not contain key material are copied directly.
       (if not Source.Key_Item.Key.Contains_Key_Data
        then Target = Source and then Status = Success)

       --  If Target was written, then it never contains key material
       --  (it contains a key ID only).
       and then
         (if Status = Success
          then not Target.Key_Item.Key.Contains_Key_Data
          else Target = Target'Old);
   --  Install a key into the crypto engine and set the Target descriptor
   --  to Source.

end AdaBee.MAC.MLME.PIB.Key_ID_Lookup_Operations;
