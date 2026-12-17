--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.PHY;
with AdaBee.Random;

package body AdaBee.MAC.MLME.RNG
  with SPARK_Mode, Refined_State => (RNG_State => RNG_Instance)
is

   RNG_Instance : AdaBee.Random.Generator;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize is
      use Interfaces;

      Bytes  : Byte_Array (1 .. 8)
      with Relaxed_Initialization;

      Seed   : Interfaces.Unsigned_64;
      Success : Boolean;

   begin
      --  Use a combination of hardware entropy and the device's unique EUI-64.
      --
      --  The hardware entropy ensures a different random sequence on each
      --  boot, but if that fails then the device's unique EUI-64 acts as a
      --  fallback to at least ensure a unique random sequence among multiple
      --  devices.

      AdaBee.Hardware_Entropy.Get_Entropy_Bytes (Bytes, Success);

      if Success then
         Seed :=
           Unsigned_64 (Bytes (1))
           or Shift_Left (Unsigned_64 (Bytes (2)), 8)
           or Shift_Left (Unsigned_64 (Bytes (3)), 16)
           or Shift_Left (Unsigned_64 (Bytes (4)), 24)
           or Shift_Left (Unsigned_64 (Bytes (5)), 32)
           or Shift_Left (Unsigned_64 (Bytes (6)), 40)
           or Shift_Left (Unsigned_64 (Bytes (7)), 48)
           or Shift_Left (Unsigned_64 (Bytes (8)), 56);
      else
         Seed := 0;
      end if;

      Seed := Seed xor AdaBee.PHY.Get_Device_ID;

      AdaBee.Random.Initialize (RNG_Instance, Seed);
   end Initialize;

   --------------------
   -- Get_Random_U32 --
   --------------------

   procedure Get_Random_U32 (Value : out Interfaces.Unsigned_32) is
   begin
      AdaBee.Random.Get_Random_U32 (RNG_Instance, Value);
   end Get_Random_U32;

end AdaBee.MAC.MLME.RNG;
