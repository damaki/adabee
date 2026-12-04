--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package body AdaBee.MAC.MLME.PIB.Key_ID_Lookup_Operations
  with SPARK_Mode
is
   use type AdaBee.MAC.Frames.Headers.Key_ID_Mode_Field;
   use type AdaBee.MAC.Frames.Headers.PAN_ID_Field;
   use type AdaBee.MAC.Frames.Headers.Variant_Address;
   use type AdaBee.MAC.MLME.SAP.Key_Lookup_Method_Kind;
   use type AdaBee.MAC.MLME.Security_Types.Sec_Key_ID_Lookup_List_Index;

   use all type AdaBee.MAC.Frames.Headers.Address_Mode_Field;

   function Find_Key_ID_Lookup_Descriptor
     (ID : SAP.Sec_Key_ID_Lookup_ID)
      return Security_Types.Sec_Key_ID_Lookup_List_Extended_Index
   with
     Global         => (Input => PIB.Sec_DB),
     Contract_Cases =>
       (ID.Lookup_Method = SAP.By_Index          =>
          --  Lookups by index always succeed, and return the index directly
          Find_Key_ID_Lookup_Descriptor'Result = ID.Key_Index,

        ID.Lookup_Method = SAP.By_Key_ID         =>
          --  No_Key is returned if and only if there are no matching entry
          --  with the specified key ID was found.
          (Find_Key_ID_Lookup_Descriptor'Result /= Security_Types.No_Key)
          = (for some D of PIB.Sec_DB.Sec_Key_ID_Lookup_List =>
               Security_Types.Key_ID_Equal (D, ID.Key_ID))

          --  If a valid index was returned, then it denotes the key that
          --  matches the target ID.
          and then
            (if Find_Key_ID_Lookup_Descriptor'Result /= Security_Types.No_Key
             then
               Security_Types.Key_ID_Equal
                 (PIB.Sec_DB.Sec_Key_ID_Lookup_List
                    (Find_Key_ID_Lookup_Descriptor'Result),
                  ID.Key_ID)),

        ID.Lookup_Method = SAP.By_Device_Address =>
          --  No_Key is returned if and only if there are no matching entry
          --  with the specified device address information was found.
          (Find_Key_ID_Lookup_Descriptor'Result /= Security_Types.No_Key)
          = (for some D of PIB.Sec_DB.Sec_Key_ID_Lookup_List =>
               D.Key_ID_Mode = 0
               and then D.Key_Device_PAN_ID = ID.Key_Device_PAN_ID
               and then D.Key_Device_Addr = ID.Key_Device_Addr)

          --  If a valid index was returned, then it denotes the key that
          --  matches the target device address information.
          and then
            (if Find_Key_ID_Lookup_Descriptor'Result /= Security_Types.No_Key
             then
               PIB.Sec_DB.Sec_Key_ID_Lookup_List
                 (Find_Key_ID_Lookup_Descriptor'Result)
                 .Key_ID_Mode
               = 0
               and then
                 PIB.Sec_DB.Sec_Key_ID_Lookup_List
                   (Find_Key_ID_Lookup_Descriptor'Result)
                   .Key_Device_PAN_ID
                 = ID.Key_Device_PAN_ID
               and then
                 PIB.Sec_DB.Sec_Key_ID_Lookup_List
                   (Find_Key_ID_Lookup_Descriptor'Result)
                   .Key_Device_Addr
                 = ID.Key_Device_Addr)),
     Post           =>
       (if ID.Lookup_Method = SAP.By_Index
        then Find_Key_ID_Lookup_Descriptor'Result = ID.Key_Index);
   --  Seach the secKeyIdLookupList PIB attribute for an entry that matches
   --  the specified ID.

   -----------------------------------
   -- Find_Key_ID_Lookup_Descriptor --
   -----------------------------------

   function Find_Key_ID_Lookup_Descriptor
     (ID : SAP.Sec_Key_ID_Lookup_ID)
      return Security_Types.Sec_Key_ID_Lookup_List_Extended_Index is
   begin
      case ID.Lookup_Method is
         when SAP.By_Index          =>
            return ID.Key_Index;

         when SAP.By_Key_ID         =>
            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               pragma
                 Loop_Invariant
                   (for all J in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range =>
                      (if J < I
                       then
                         not Security_Types.Key_ID_Equal
                               (PIB.Sec_DB.Sec_Key_ID_Lookup_List (J),
                                ID.Key_ID)));

               if Security_Types.Key_ID_Equal
                    (PIB.Sec_DB.Sec_Key_ID_Lookup_List (I), ID.Key_ID)
               then
                  return I;
               end if;
            end loop;

         when SAP.By_Device_Address =>
            for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
               pragma
                 Loop_Invariant
                   (for all J in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range =>
                      (if J < I
                       then
                         PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode /= 0
                         or else
                           PIB.Sec_DB.Sec_Key_ID_Lookup_List (I)
                             .Key_Device_PAN_ID
                           /= ID.Key_Device_PAN_ID
                         or else
                           PIB.Sec_DB.Sec_Key_ID_Lookup_List (I)
                             .Key_Device_Addr
                           /= ID.Key_Device_Addr));

               if PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 0
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Device_PAN_ID
                   = ID.Key_Device_PAN_ID
                 and then
                   PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Device_Addr
                   = ID.Key_Device_Addr
               then
                  return I;
               end if;
            end loop;
      end case;

      return Security_Types.No_Key;
   end Find_Key_ID_Lookup_Descriptor;

   -----------------------------------
   -- Insert_Sec_Key_ID_Lookup_List --
   -----------------------------------

   procedure Insert_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   is
      Op        : SAP.Sec_Key_ID_Lookup_List_Operation renames
        Request.Key_ID_Lookup_List_Op;
      Free_Slot : Security_Types.Sec_Key_ID_Lookup_List_Index'Base :=
        Security_Types.Sec_Key_ID_Lookup_List_Index'First - 1;
   begin

      --  Find a free slot, and check for any existing entries that match the
      --  key ID.

      for I in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range loop
         pragma
           Loop_Invariant
             (for all J in PIB.Sec_DB.Sec_Key_ID_Lookup_List'Range =>
                (if J < I
                 then
                   not Security_Types.Key_ID_Equal
                         (Op.Descriptor,
                          PIB.Sec_DB.Sec_Key_ID_Lookup_List (J))));

         pragma
           Loop_Invariant
             (if Free_Slot >= Security_Types.Sec_Key_ID_Lookup_List_Index'First
              then Free_Slot in Security_Types.Sec_Key_ID_Lookup_List_Index);

         if Security_Types.Key_ID_Equal
              (Op.Descriptor, PIB.Sec_DB.Sec_Key_ID_Lookup_List (I))
         then
            if Op.Allow_Overwrite then

               Confirm :=
                 (PIB_Attribute => Sec_Key_ID_Lookup_List, Status => Success);

               Install_Key_And_Set_Descriptor
                 (Source => Op.Descriptor,
                  Target => Sec_DB.Sec_Key_ID_Lookup_List (I),
                  Status => Confirm.Status);
            else
               Confirm :=
                 (PIB_Attribute => Sec_Key_ID_Lookup_List,
                  Status        => Invalid_Parameter);
            end if;

            return;

         elsif PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_ID_Mode = 0
           and then
             PIB.Sec_DB.Sec_Key_ID_Lookup_List (I).Key_Device_Addr.Mode
             = Not_Present
         then
            Free_Slot := I;
         end if;
      end loop;

      if Free_Slot >= Security_Types.Sec_Key_ID_Lookup_List_Index'First then
         Confirm :=
           (PIB_Attribute => Sec_Key_ID_Lookup_List, Status => Success);

         Install_Key_And_Set_Descriptor
           (Source => Op.Descriptor,
            Target => Sec_DB.Sec_Key_ID_Lookup_List (Free_Slot),
            Status => Confirm.Status);
      else
         Confirm :=
           (PIB_Attribute => Sec_Key_ID_Lookup_List, Status => Limit_Reached);
      end if;
   end Insert_Sec_Key_ID_Lookup_List;

   ------------------------------------
   -- Install_Key_And_Set_Descriptor --
   ------------------------------------

   procedure Install_Key_And_Set_Descriptor
     (Source : Security_Types.Key_ID_Lookup_Descriptor;
      Target : in out Security_Types.Key_ID_Lookup_Descriptor;
      Status : in out Status_Code)
   is
      use all type AdaBee.Crypto.Status_Code;
      use all type AdaBee.Crypto.Algorithm_Kind;

      New_Key : Security_Types.Key_Holder;

      Crypto_Status : AdaBee.Crypto.Status_Code;
      Allocated_ID  : AdaBee.Crypto.Key_ID;
   begin
      if Source.Key_Item.Key.Contains_Key_Data then
         case Source.Key_Item.Key.AEAD_Algorithm is
            when AES_128_CCM_Star =>
               AdaBee.Crypto.Import_Key
                 (Key       => Source.Key_Item.Key.Key_128,
                  Algorithm => AES_128_CCM_Star,
                  ID        => Allocated_ID,
                  Status    => Crypto_Status);

               New_Key :=
                 (AEAD_Algorithm    => AES_128_CCM_Star,
                  Contains_Key_Data => False,
                  Key_ID            => Allocated_ID);

            when AES_128_CCM      =>
               AdaBee.Crypto.Import_Key
                 (Key       => Source.Key_Item.Key.Key_128,
                  Algorithm => AES_128_CCM,
                  ID        => Allocated_ID,
                  Status    => Crypto_Status);

               New_Key :=
                 (AEAD_Algorithm    => AES_128_CCM,
                  Contains_Key_Data => False,
                  Key_ID            => Allocated_ID);

            when AES_256_CCM      =>
               AdaBee.Crypto.Import_Key
                 (Key       => Source.Key_Item.Key.Key_256,
                  Algorithm => AES_256_CCM,
                  ID        => Allocated_ID,
                  Status    => Crypto_Status);

               New_Key :=
                 (AEAD_Algorithm    => AES_256_CCM,
                  Contains_Key_Data => False,
                  Key_ID            => Allocated_ID);
         end case;

         if Crypto_Status /= Success then
            Status := Security_Error;
         else
            Target :=
              (Source
               with delta
                 Key_Item => (Source.Key_Item with delta Key => New_Key));
         end if;
      else
         Target := Source;
      end if;
   end Install_Key_And_Set_Descriptor;

   ----------------------------------------
   -- Process_GET_Sec_Key_ID_Lookup_List --
   ----------------------------------------

   procedure Process_GET_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_GET_Req_Type; Confirm : out SAP.MLME_GET_Cfm_Type)
   is
      Key_Index : Security_Types.Sec_Key_ID_Lookup_List_Extended_Index;
   begin

      Key_Index := Find_Key_ID_Lookup_Descriptor (Request.Key_Lookup_ID);

      if Key_Index /= Security_Types.No_Key then
         Confirm :=
           (PIB_Attribute  => Sec_Key_ID_Lookup_List,
            Status         => Success,
            Key_Descriptor => PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index),
            Key_Index      => Key_Index);
      else
         Confirm :=
           (PIB_Attribute => Sec_Key_ID_Lookup_List,
            Status        => Unavailable_Key);
      end if;
   end Process_GET_Sec_Key_ID_Lookup_List;

   ----------------------------------------
   -- Process_SET_Sec_Key_ID_Lookup_List --
   ----------------------------------------

   procedure Process_SET_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type) is
   begin
      case Request.Key_ID_Lookup_List_Op.Operation is
         when SAP.Insert =>
            Insert_Sec_Key_ID_Lookup_List (Request, Confirm);

         when SAP.Remove =>
            Remove_Sec_Key_ID_Lookup_List (Request, Confirm);
      end case;
   end Process_SET_Sec_Key_ID_Lookup_List;

   -----------------------------------
   -- Remove_Sec_Key_ID_Lookup_List --
   -----------------------------------

   procedure Remove_Sec_Key_ID_Lookup_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   is
      Key_Index : Security_Types.Sec_Key_ID_Lookup_List_Extended_Index;
   begin

      Key_Index :=
        Find_Key_ID_Lookup_Descriptor
          (Request.Key_ID_Lookup_List_Op.Descriptor_ID);

      if Key_Index /= Security_Types.No_Key then
         PIB.Sec_DB.Sec_Key_ID_Lookup_List (Key_Index) := (others => <>);

         Confirm :=
           (PIB_Attribute => Sec_Key_ID_Lookup_List, Status => Success);
      else
         Confirm :=
           (PIB_Attribute => Sec_Key_ID_Lookup_List,
            Status        => Unavailable_Key);
      end if;
   end Remove_Sec_Key_ID_Lookup_List;

end AdaBee.MAC.MLME.PIB.Key_ID_Lookup_Operations;
