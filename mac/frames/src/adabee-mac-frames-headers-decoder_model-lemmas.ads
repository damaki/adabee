--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas
  with Ghost, SPARK_Mode, Always_Terminates
is

   -------------------------
   -- Preservation Lemmas --
   -------------------------

   --  These lemmas prove that the model fields in the MAC header (MHR) are
   --  preserved across two buffers when the memory containing the MHR is
   --  equal.

   procedure Lemma_Frame_Control_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then F2'Length >= Get_Frame_Control_Length (F1)
       and then
         F1 (F1'First .. F1'First + (Get_Frame_Control_Length (F1) - 1))
         = F2 (F2'First .. F2'First + (Get_Frame_Control_Length (F1) - 1)),
     Post =>
       Get_Frame_Type (F2) = Get_Frame_Type (F1)
       and then Get_MP_S_FC (F2) = Get_MP_S_FC (F1)
       and then
         (if Get_Frame_Type (F1) = Multipurpose
            and then Get_MP_S_FC (F1).Long_Frame_Control = Long
          then Get_MP_L_FC (F2) = Get_MP_L_FC (F1))
       and then
         (if Get_Frame_Type (F1) /= Multipurpose
          then Get_FC (F2) = Get_FC (F1))
       and then Frame_Control_Valid (F2);

   procedure Lemma_Addressing_Fields_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then F1'Length >= Get_Aux_Security_Header_Offset (F1)
       and then F2'Length >= Get_Aux_Security_Header_Offset (F1)
       and then
         F1 (F1'First .. F1'First + (Get_Aux_Security_Header_Offset (F1) - 1))
         = F2
             (F2'First
              .. F2'First + (Get_Aux_Security_Header_Offset (F1) - 1)),
     Post =>
       Get_Sequence_Number (F2) = Get_Sequence_Number (F1)
       and Get_Destination_Address (F2) = Get_Destination_Address (F1)
       and Get_Source_Address (F2) = Get_Source_Address (F1)
       and Get_Destination_PAN_ID (F2) = Get_Destination_PAN_ID (F1)
       and Get_Source_PAN_ID (F2) = Get_Source_PAN_ID (F1);

   procedure Lemma_Security_Control_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       Is_Security_Control_Present (F2) = Is_Security_Control_Present (F1)
       and then
         (if Is_Security_Control_Present (F1)
          then Get_Security_Control (F2) = Get_Security_Control (F1))
       and then Security_Control_Valid (F2);

   procedure Lemma_Frame_Counter_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       (if Is_Aux_Security_Header_Present (F1)
        then Get_Frame_Counter (F2) = Get_Frame_Counter (F1));

   procedure Lemma_Key_ID_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       (if Is_Aux_Security_Header_Present (F1)
        then Get_Key_ID (F2) = Get_Key_ID (F1));

   procedure Lemma_Aux_Security_Header_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post => Get_Aux_Security_Header (F2) = Get_Aux_Security_Header (F1);

   procedure Lemma_MHR_Offsets_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       Get_Sequence_Number_Offset (F2) = Get_Sequence_Number_Offset (F1)
       and
         Get_Destination_Address_Offset (F2)
         = Get_Destination_Address_Offset (F1)
       and Get_Source_Address_Offset (F2) = Get_Source_Address_Offset (F1)
       and
         Get_Destination_PAN_ID_Offset (F2)
         = Get_Destination_PAN_ID_Offset (F1)
       and Get_Source_PAN_ID_Offset (F2) = Get_Source_PAN_ID_Offset (F1)
       and
         Get_Aux_Security_Header_Offset (F2)
         = Get_Aux_Security_Header_Offset (F1)
       and Get_Frame_Counter_Offset (F2) = Get_Frame_Counter_Offset (F1)
       and Get_Key_ID_Offset (F2) = Get_Key_ID_Offset (F1)
       and Get_Header_IEs_Offset (F2) = Get_Header_IEs_Offset (F1);

   procedure Lemma_MHR_Lengths_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Frame_Control_Valid (F1)
       and then Security_Control_Valid (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       Get_Sequence_Number_Length (F2) = Get_Sequence_Number_Length (F1)
       and
         Get_Destination_Address_Length (F2)
         = Get_Destination_Address_Length (F1)
       and Get_Source_Address_Length (F2) = Get_Source_Address_Length (F1)
       and
         Get_Destination_PAN_ID_Length (F2)
         = Get_Destination_PAN_ID_Length (F1)
       and Get_Source_PAN_ID_Length (F2) = Get_Source_PAN_ID_Length (F1)
       and
         Get_Aux_Security_Header_Length (F2)
         = Get_Aux_Security_Header_Length (F1)
       and Get_Frame_Counter_Length (F2) = Get_Frame_Counter_Length (F1)
       and Get_Key_ID_Length (F2) = Get_Key_ID_Length (F1);

   procedure Lemma_Header_IEs_Preserved (F1, F2 : Byte_Array)
   with
     Pre  =>
       Is_MHR_Valid (F1)
       and then F1'Length >= MHR_Length (F1)
       and then F2'Length = F1'Length
       and then
         F1 (F1'First .. F1'First + (MHR_Length (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length (F1) - 1)),
     Post =>
       Is_Header_IEs_Present (F2) = Is_Header_IEs_Present (F1)
       and then Is_Header_IEs_Valid (F2)
       and then Get_Header_IEs_Length (F2) = Get_Header_IEs_Length (F1);

   procedure Lemma_MHR_Preserved_Excluding_IEs (F1, F2 : Byte_Array)
   with
     Pre  =>
       Is_MHR_Valid_Excluding_IEs (F1)
       and then F1'Length >= MHR_Length_Excluding_IEs (F1)
       and then F2'Length >= MHR_Length_Excluding_IEs (F1)
       and then
         F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
     Post =>
       Get_Frame_Type (F2) = Get_Frame_Type (F1)
       and then Get_MP_S_FC (F2) = Get_MP_S_FC (F1)
       and then
         (if Get_Frame_Type (F1) = Multipurpose
            and then Get_MP_S_FC (F1).Long_Frame_Control = Long
          then Get_MP_L_FC (F2) = Get_MP_L_FC (F1))
       and then
         (if Get_Frame_Type (F1) /= Multipurpose
          then Get_FC (F2) = Get_FC (F1))
       and then Frame_Control_Valid (F2)
       and then
         Is_Security_Control_Present (F2) = Is_Security_Control_Present (F1)
       and then
         (if Is_Security_Control_Present (F1)
          then Get_Security_Control (F2) = Get_Security_Control (F1))
       and then Security_Control_Valid (F2)
       and then Get_Sequence_Number (F2) = Get_Sequence_Number (F1)
       and then Get_Destination_Address (F2) = Get_Destination_Address (F1)
       and then Get_Source_Address (F2) = Get_Source_Address (F1)
       and then Get_Destination_PAN_ID (F2) = Get_Destination_PAN_ID (F1)
       and then Get_Source_PAN_ID (F2) = Get_Source_PAN_ID (F1)
       and then Get_Aux_Security_Header (F2) = Get_Aux_Security_Header (F1)
       and then Is_MHR_Valid_Excluding_IEs (F2);

   procedure Lemma_MHR_Valid_Preserved (F1, F2 : Byte_Array)
   with
     Pre =>
       Is_MHR_Valid (F1)
       and then F2'Length = F1'Length
       and then
         F1 (F1'First .. F1'First + (MHR_Length (F1) - 1))
         = F2 (F2'First .. F2'First + (MHR_Length (F1) - 1)),
     Post => Is_MHR_Valid (F2);

end AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas;
