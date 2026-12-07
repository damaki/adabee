--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package body AdaBee.MAC.MLME.PIB.Device_List_Operations
with SPARK_Mode
is

   ----------------------------
   -- Insert_Sec_Device_List --
   ----------------------------

   procedure Insert_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   is
      Op        : SAP.Sec_Device_List_Operation renames Request.Device_List_Op;
      Free_Slot : Security_Types.Sec_Device_List_Index'Base :=
        Security_Types.Sec_Device_List_Index'First - 1;
   begin

      --  Check for an existing entry

      for I in PIB.Sec_DB.Sec_Device_List'Range loop
         --  No visited device descriptor matches the extended address
         pragma
           Loop_Invariant
             (for all J in PIB.Sec_DB.Sec_Device_List'Range =>
                (if J < I
                 then
                   PIB.Sec_DB.Sec_Device_List (J).Ext_Address
                   /= Op.Descriptor.Ext_Address));

         --  If Free_Slot is a valid index, then it denotes a slot that is free
         pragma
           Loop_Invariant
             (if Free_Slot >= Security_Types.Sec_Device_List_Index'First
              then
                Free_Slot in Security_Types.Sec_Device_List_Index
                and then
                  PIB.Sec_DB.Sec_Device_List (Free_Slot).Short_Address
                  = Frames.Headers.Invalid_Short_Address
                and then
                  PIB.Sec_DB.Sec_Device_List (Free_Slot).Ext_Address
                  = Frames.Headers.Broadcast_Extended_Address);

         declare
            D : Security_Types.Device_Descriptor renames
              PIB.Sec_DB.Sec_Device_List (I);
         begin
            if D.Ext_Address = Op.Descriptor.Ext_Address then
               if Op.Allow_Overwrite then
                  D := Op.Descriptor;
                  Confirm :=
                    (PIB_Attribute => Sec_Device_List, Status => Success);
               else
                  Confirm :=
                    (PIB_Attribute => Sec_Device_List,
                     Status        => Invalid_Parameter);
               end if;

               return;

            elsif Free_Slot < Security_Types.Sec_Device_List_Index'First
              and then
                D.Ext_Address = Frames.Headers.Broadcast_Extended_Address
              and then D.Short_Address = Frames.Headers.Invalid_Short_Address
            then
               Free_Slot := I;
            end if;
         end;
      end loop;

      --  No existing entry was found. Add into a free slot, if one was
      --  found.

      if Free_Slot >= Security_Types.Sec_Device_List_Index'First then
         PIB.Sec_DB.Sec_Device_List (Free_Slot) := Op.Descriptor;

         Confirm := (PIB_Attribute => Sec_Device_List, Status => Success);
      else
         Confirm :=
           (PIB_Attribute => Sec_Device_List, Status => Limit_Reached);
      end if;
   end Insert_Sec_Device_List;

   ---------------------------------
   -- Process_GET_Sec_Device_List --
   ---------------------------------

   procedure Process_GET_Sec_Device_List
     (Request : SAP.MLME_GET_Req_Type; Confirm : out SAP.MLME_GET_Cfm_Type) is
   begin
      case Request.Device_ID.Lookup_Method is
         when SAP.By_Index            =>
            Confirm :=
              (PIB_Attribute     => Sec_Device_List,
               Status            => Success,
               Device_Descriptor =>
                 PIB.Sec_DB.Sec_Device_List (Request.Device_ID.Device_Index),
               Device_Index      => Request.Device_ID.Device_Index);

         when SAP.By_Short_Address    =>
            for I in PIB.Sec_DB.Sec_Device_List'Range loop
               if PIB.Sec_DB.Sec_Device_List (I).Short_Address
                 = Request.Device_ID.Device_Short_Address
               then
                  Confirm :=
                    (PIB_Attribute     => Sec_Device_List,
                     Status            => Success,
                     Device_Descriptor => PIB.Sec_DB.Sec_Device_List (I),
                     Device_Index      => I);
                  return;
               end if;
            end loop;

            Confirm :=
              (PIB_Attribute => Sec_Device_List, Status => Invalid_Parameter);

         when SAP.By_Extended_Address =>
            for I in PIB.Sec_DB.Sec_Device_List'Range loop
               if PIB.Sec_DB.Sec_Device_List (I).Ext_Address
                 = Request.Device_ID.Device_Extended_Address
               then
                  Confirm :=
                    (PIB_Attribute     => Sec_Device_List,
                     Status            => Success,
                     Device_Descriptor => PIB.Sec_DB.Sec_Device_List (I),
                     Device_Index      => I);
                  return;
               end if;
            end loop;

            Confirm :=
              (PIB_Attribute => Sec_Device_List, Status => Invalid_Parameter);

      end case;
   end Process_GET_Sec_Device_List;

   ---------------------------------
   -- Process_SET_Sec_Device_List --
   ---------------------------------

   procedure Process_SET_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type) is
   begin
      case Request.Device_List_Op.Operation is
         when SAP.Insert =>
            Insert_Sec_Device_List (Request, Confirm);

         when SAP.Remove =>
            Remove_Sec_Device_List (Request, Confirm);
      end case;
   end Process_SET_Sec_Device_List;

   ----------------------------
   -- Remove_Sec_Device_List --
   ----------------------------

   procedure Remove_Sec_Device_List
     (Request : SAP.MLME_SET_Req_Type; Confirm : out SAP.MLME_SET_Cfm_Type)
   is
      Op : SAP.Sec_Device_List_Operation renames Request.Device_List_Op;
   begin
      case Op.Descriptor_ID.Lookup_Method is
         when SAP.By_Index            =>
            PIB.Sec_DB.Sec_Device_List (Op.Descriptor_ID.Device_Index) :=
              (others => <>);

            Confirm := (PIB_Attribute => Sec_Device_List, Status => Success);

         when SAP.By_Short_Address    =>

            Confirm :=
              (PIB_Attribute => Sec_Device_List, Status => Invalid_Parameter);

            for D of PIB.Sec_DB.Sec_Device_List loop
               if D.Short_Address = Op.Descriptor_ID.Device_Short_Address then
                  D := (others => <>);

                  Confirm :=
                    (PIB_Attribute => Sec_Device_List, Status => Success);
               end if;
            end loop;

         when SAP.By_Extended_Address =>

            for D of PIB.Sec_DB.Sec_Device_List loop
               if D.Ext_Address = Op.Descriptor_ID.Device_Extended_Address then
                  D := (others => <>);

                  Confirm :=
                    (PIB_Attribute => Sec_Device_List, Status => Success);
                  return;
               end if;
            end loop;

            Confirm :=
              (PIB_Attribute => Sec_Device_List, Status => Invalid_Parameter);
      end case;
   end Remove_Sec_Device_List;

end AdaBee.MAC.MLME.PIB.Device_List_Operations;