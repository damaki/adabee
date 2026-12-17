--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--

package body AdaBee.MAC.MLME.SAP
  with SPARK_Mode, Refined_State => (Confirm_Monitors => Monitors)
is

   ----------------------------
   -- Notify_Confirm_Pending --
   ----------------------------

   procedure Notify_Confirm_Pending (TID : Transaction_ID_Range) is
   begin
      Monitors (TID).Notify;
      AdaBee.MAC.MLME.Task_Control.MAC_Events.Notify;
   end Notify_Confirm_Pending;

   -----------------------------
   -- Notify_Response_Pending --
   -----------------------------

   procedure Notify_Response_Pending (TID : Positive) is
      pragma Unreferenced (TID);
   begin
      AdaBee.MAC.MLME.Task_Control.Poke_MLME_Task;
   end Notify_Response_Pending;

   -------------
   -- Monitor --
   -------------

   protected body Monitor is

      ----------
      -- Wait --
      ----------

      entry Wait when Signalled is
      begin
         Signalled := False;
      end Wait;

      ------------
      -- Notify --
      ------------

      procedure Notify is
      begin
         Signalled := True;
      end Notify;

      -----------
      -- Clear --
      -----------

      procedure Clear is
      begin
         Signalled := False;
      end Clear;

   end Monitor;

   --------------------------------
   -- Lemma_Valid_PAN_Descriptor --
   --------------------------------

   procedure Lemma_Valid_PAN_Descriptor
     (RI_Desc : PAN_Descriptor_Type; Desc : PAN_Descriptor_Type)
   is
      PL_F : constant Positive := Payload_IEs_First (RI_Desc);
      PL_L : constant Natural := Payload_IEs_Last (RI_Desc);

      Header_IEs : constant Byte_Array :=
        RI_Desc.Payload (1 .. RI_Desc.Header_IEs_Length);

      Payload_IEs : constant Byte_Array := RI_Desc.Payload (PL_F .. PL_L);
   begin

      pragma
        Assert (Header_IEs = RI_Desc.Payload (1 .. RI_Desc.Header_IEs_Length));

      pragma Assert (Payload_IEs = RI_Desc.Payload (PL_F .. PL_L));

      pragma
        Assert
          (if RI_Desc.Header_IEs_Length > 0
           then
             Frames.Info_Elements.Headers.Lists.Formal_Model.Valid_IE_List
               (RI_Desc.Payload (1 .. RI_Desc.Header_IEs_Length)));

      pragma
        Assert
          (if RI_Desc.Payload_IEs_Length > 0
           then
             Frames.Info_Elements.Payloads.Payload_And_Nested_IE_Lists_Valid
               (RI_Desc.Payload (PL_F .. PL_L)));

      if RI_Desc.Header_IEs_Length > 0 then
         Frames
           .Info_Elements
           .Headers
           .Lemmas
           .Lemma_IE_List_Length_Implies_Terminated
              (RI_Desc.Payload (1 .. RI_Desc.Header_IEs_Length), 1);

         Frames.Info_Elements.Headers.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => RI_Desc.Payload (1 .. RI_Desc.Header_IEs_Length),
            B2 => Header_IEs,
            X1 => 1,
            X2 => 1);

         Frames.Info_Elements.Headers.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => Header_IEs,
            B2 => Desc.Payload (1 .. Desc.Header_IEs_Length),
            X1 => 1,
            X2 => 1);
      end if;

      if RI_Desc.Payload_IEs_Length > 0 then
         Frames
           .Info_Elements
           .Payloads
           .Lemmas
           .Lemma_IE_List_Length_Implies_Terminated
              (RI_Desc.Payload (PL_F .. PL_L), PL_F);

         Frames.Info_Elements.Payloads.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => RI_Desc.Payload (PL_F .. PL_L),
            B2 => Payload_IEs,
            X1 => PL_F,
            X2 => PL_F);

         Frames.Info_Elements.Payloads.Lemmas.Lemma_Valid_IE_List_Preserved
           (B1 => Payload_IEs,
            B2 => Desc.Payload (PL_F .. PL_L),
            X1 => PL_F,
            X2 => PL_F);

         Frames.Info_Elements.Payloads.Lemma_Nested_IE_Lists_Valid_Preserved
           (B1 => RI_Desc.Payload (PL_F .. PL_L),
            B2 => Payload_IEs,
            X1 => PL_F,
            X2 => PL_F);

         Frames.Info_Elements.Payloads.Lemma_Nested_IE_Lists_Valid_Preserved
           (B1 => Payload_IEs,
            B2 => Desc.Payload (PL_F .. PL_L),
            X1 => PL_F,
            X2 => PL_F);
      end if;
   end Lemma_Valid_PAN_Descriptor;

   ------------------------------------------
   -- Lemma_Valid_PAN_Descriptor_Preserved --
   ------------------------------------------

   procedure Lemma_Valid_PAN_Descriptors_Preserved
     (A, B : PAN_Descriptor_Array) is
   begin
      null;
   end Lemma_Valid_PAN_Descriptors_Preserved;

end AdaBee.MAC.MLME.SAP;
