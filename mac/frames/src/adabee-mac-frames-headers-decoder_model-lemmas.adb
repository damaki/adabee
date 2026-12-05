--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

with SPARK.Cut_Operations; use SPARK.Cut_Operations;

package body AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas
  with SPARK_Mode
is

   procedure Lemma_Slice_Equal
     (F1, F2 : Byte_Array; Offset : Natural; Length : Natural)
   with
     Pre  =>
       F1'Length = F2'Length
       and then F1 = F2
       and then Offset < F1'Length
       and then Length <= F1'Length
       and then Offset <= F1'Length - Length,
     Post =>
       F1 (F1'First + Offset .. F1'First + Offset + (Length - 1))
       = F2 (F2'First + Offset .. F2'First + Offset + (Length - 1));

   -----------------------
   -- Lemma_Slice_Equal --
   -----------------------

   procedure Lemma_Slice_Equal
     (F1, F2 : Byte_Array; Offset : Natural; Length : Natural) is
   begin
      null;
   end Lemma_Slice_Equal;

   -----------------------------------
   -- Lemma_Frame_Control_Preserved --
   -----------------------------------

   procedure Lemma_Frame_Control_Preserved (F1, F2 : Byte_Array) is
   begin
      null;
   end Lemma_Frame_Control_Preserved;

   --------------------------------------
   -- Lemma_Security_Control_Preserved --
   --------------------------------------

   procedure Lemma_Security_Control_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
   end Lemma_Security_Control_Preserved;

   ---------------------------------------
   -- Lemma_Addressing_Fields_Preserved --
   ---------------------------------------

   procedure Lemma_Addressing_Fields_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);

      pragma
        Assert
          (Get_Aux_Security_Header_Offset (F2)
           = Get_Aux_Security_Header_Offset (F1));
   end Lemma_Addressing_Fields_Preserved;

   -----------------------------------
   -- Lemma_Frame_Counter_Preserved --
   -----------------------------------

   procedure Lemma_Frame_Counter_Preserved (F1, F2 : Byte_Array) is
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Get_Security_Control);
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Frame_Control_Valid);
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Security_Control_Valid);

      Offset : Natural;
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);

      if Is_Security_Control_Present (F1) then
         if Is_Frame_Counter_Present (F1) then
            pragma
              Assert
                (Get_Frame_Counter_Offset (F2)
                 = Get_Frame_Counter_Offset (F1));

            pragma
              Assert
                (Get_Frame_Counter_Length (F2)
                 = Get_Frame_Counter_Length (F1));

            Offset := Get_Frame_Counter_Offset (F1);

            pragma
              Assert
                (By
                   (Premise     =>
                      Get_Frame_Counter_Length (F1) = 4
                      and then
                        Get_Security_Control (F2).FC_Suppression
                        = Get_Security_Control (F1).FC_Suppression
                      and then
                        Get_Security_Control (F1).FC_Suppression
                        = Not_Suppressed
                      and then
                        F1
                          (F1'First + Get_Frame_Counter_Offset (F1)
                           .. F1'First + Get_Frame_Counter_Offset (F1) + 3)
                        = F2
                            (F2'First + Get_Frame_Counter_Offset (F1)
                             .. F2'First + Get_Frame_Counter_Offset (F1) + 3)
                      and then
                        Frame_Counter_Field'
                          (From_Bytes
                             (F1 (F1'First + Offset .. F1'First + Offset + 3)))
                        = Frame_Counter_Field'
                            (From_Bytes
                               (F2
                                  (F2'First + Offset
                                   .. F2'First + Offset + 3))),
                    Consequence =>
                      Get_Frame_Counter_At
                        (F2, Get_Frame_Counter_Offset (F2), Not_Suppressed)
                      = Get_Frame_Counter_At
                          (F1,
                           Get_Frame_Counter_Offset (F1),
                           Not_Suppressed)));

            pragma
              Assert_And_Cut (Get_Frame_Counter (F2) = Get_Frame_Counter (F1));
         else
            pragma
              Assert_And_Cut (Get_Frame_Counter (F2) = Get_Frame_Counter (F1));
         end if;
      end if;
   end Lemma_Frame_Counter_Preserved;

   ----------------------------
   -- Lemma_Key_ID_Preserved --
   ----------------------------

   procedure Lemma_Key_ID_Preserved (F1, F2 : Byte_Array) is
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Get_Security_Control);
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Frame_Control_Valid);
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Security_Control_Valid);
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);

      if Is_Security_Control_Present (F1) then
         pragma Assert (Get_Key_ID_Offset (F2) = Get_Key_ID_Offset (F1));
         pragma Assert (Get_Key_ID_Length (F2) = Get_Key_ID_Length (F1));
         pragma
           Assert
             (Get_Security_Control (F2).Key_ID_Mode
              = Get_Security_Control (F1).Key_ID_Mode);

         case Get_Security_Control (F1).Key_ID_Mode is
            when 0 =>
               pragma Assert_And_Cut (Get_Key_ID (F2) = Get_Key_ID (F1));

            when 1 =>
               pragma Assert_And_Cut (Get_Key_ID (F2) = Get_Key_ID (F1));

            when 2 =>
               pragma Assert_And_Cut (Get_Key_ID (F2) = Get_Key_ID (F1));

            when 3 =>
               pragma Assert_And_Cut (Get_Key_ID (F2) = Get_Key_ID (F1));
         end case;
      else
         pragma Assert_And_Cut (Get_Key_ID (F2) = Get_Key_ID (F1));
      end if;
   end Lemma_Key_ID_Preserved;

   -----------------------------------------
   -- Lemma_Aux_Security_Header_Preserved --
   -----------------------------------------

   procedure Lemma_Aux_Security_Header_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);
      Lemma_Frame_Counter_Preserved (F1, F2);
      Lemma_Key_ID_Preserved (F1, F2);
   end Lemma_Aux_Security_Header_Preserved;

   ---------------------------------
   -- Lemma_MHR_Offsets_Preserved --
   ---------------------------------

   procedure Lemma_MHR_Offsets_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);
   end Lemma_MHR_Offsets_Preserved;

   ---------------------------------
   -- Lemma_MHR_Lengths_Preserved --
   ---------------------------------

   procedure Lemma_MHR_Lengths_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);
   end Lemma_MHR_Lengths_Preserved;

   --------------------------------
   -- Lemma_Header_IEs_Preserved --
   --------------------------------

   procedure Lemma_Header_IEs_Preserved (F1, F2 : Byte_Array) is
      Offset             : Natural;
      Length             : Positive;
      MIC_Length         : Natural;
      F1_Last_Before_MIC : Natural;
      F2_Last_Before_MIC : Natural;
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);

      if Is_Header_IEs_Present (F1) then
         Offset := Get_Header_IEs_Offset (F1);

         MIC_Length := Get_MIC_Length (F1);

         F1_Last_Before_MIC := F1'Last - (FCS_Length + MIC_Length);
         F2_Last_Before_MIC := F2'Last - (FCS_Length + MIC_Length);

         Length :=
           Info_Elements.Headers.Lists.Formal_Model.IE_List_Length
             (F1 (F1'First + Offset .. F1_Last_Before_MIC));

         Lemma_Slice_Equal
           (F1     => F1 (F1'First .. F1'First + Offset + (Length - 1)),
            F2     => F2 (F2'First .. F2'First + Offset + (Length - 1)),
            Offset => Offset,
            Length => Length);

         Info_Elements.Headers.Lemmas.Lemma_IE_List_Length_Implies_Terminated
           (F1 (F1'First + Offset .. F1_Last_Before_MIC), F1'First + Offset);

         Info_Elements.Headers.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => F1 (F1'First + Offset .. F1_Last_Before_MIC),
            B2 => F2 (F2'First + Offset .. F2_Last_Before_MIC),
            X1 => F1'First + Offset,
            X2 => F2'First + Offset);

         Info_Elements.Headers.Lemmas.Lemma_IE_List_Length_Preserved
           (B1 => F1 (F1'First + Offset .. F1_Last_Before_MIC),
            B2 => F2 (F2'First + Offset .. F2_Last_Before_MIC),
            X1 => F1'First + Offset,
            X2 => F2'First + Offset);

         pragma
           Assert_And_Cut
             (Is_Header_IEs_Present (F2) = Is_Header_IEs_Present (F1)
              and then Is_Header_IEs_Valid (F2)
              and then
                Get_Header_IEs_Length (F2) = Get_Header_IEs_Length (F1));
      else
         pragma
           Assert_And_Cut
             (Is_Header_IEs_Present (F2) = Is_Header_IEs_Present (F1)
              and then Is_Header_IEs_Valid (F2)
              and then
                Get_Header_IEs_Length (F2) = Get_Header_IEs_Length (F1));
      end if;
   end Lemma_Header_IEs_Preserved;

   ---------------------------------------
   -- Lemma_MHR_Preserved_Excluding_IEs --
   ---------------------------------------

   procedure Lemma_MHR_Preserved_Excluding_IEs (F1, F2 : Byte_Array) is
      pragma
        Annotate
          (GNATprove,
           Hide_Info,
           "Expression_Function_Body",
           Get_Aux_Security_Header);
   begin
      Lemma_Slice_Equal
        (F1     =>
           F1 (F1'First .. F1'First + (MHR_Length_Excluding_IEs (F1) - 1)),
         F2     =>
           F2 (F2'First .. F2'First + (MHR_Length_Excluding_IEs (F1) - 1)),
         Offset => 0,
         Length => MHR_Length_Excluding_IEs (F1));

      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Addressing_Fields_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);
      Lemma_Aux_Security_Header_Preserved (F1, F2);
   end Lemma_MHR_Preserved_Excluding_IEs;

   -------------------------------
   -- Lemma_MHR_Valid_Preserved --
   -------------------------------

   procedure Lemma_MHR_Valid_Preserved (F1, F2 : Byte_Array) is
   begin
      Lemma_Frame_Control_Preserved (F1, F2);
      Lemma_Security_Control_Preserved (F1, F2);
      Lemma_Header_IEs_Preserved (F1, F2);
   end Lemma_MHR_Valid_Preserved;

end AdaBee.MAC.Frames.Headers.Decoder_Model.Lemmas;
