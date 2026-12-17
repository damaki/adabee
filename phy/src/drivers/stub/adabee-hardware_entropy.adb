--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

package body AdaBee.Hardware_Entropy
  with SPARK_Mode => Off
is
   -----------------------
   -- Get_Entropy_Bytes --
   -----------------------

   procedure Get_Entropy_Bytes (Bytes : out Byte_Array; Success : out Boolean)
   is
      pragma Unreferenced (Bytes);
   begin
      Success := False;
   end Get_Entropy_Bytes;

end AdaBee.Hardware_Entropy;
