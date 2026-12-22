--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

package AdaBee.Hardware_Entropy
  with
    SPARK_Mode,
    Abstract_State =>
      (Entropy_Source with
        Synchronous,
        External => (Async_Writers, Effective_Reads)),
    --  Models the internal state of the hardware entropy source

    Initializes    => Entropy_Source
is

   procedure Get_Entropy_Bytes (Bytes : out Byte_Array; Success : out Boolean)
   with
     Relaxed_Initialization => Bytes,
     Global                 => (In_Out => Entropy_Source),
     Post                   => (if Success then Bytes'Initialized);
   --  Get random bytes of entropy from a hardware source.

end AdaBee.Hardware_Entropy;
