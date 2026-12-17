--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  Random number generation using xoshiro128++
--
--  Derived from the C code at https://prng.di.unimi.it/xoshiro128plusplus.c
--  Based on the paper at https://arxiv.org/pdf/1805.01407
--  Authors: David Blackman and Sebastiano Vigna
--
--  SplitMix derived from the C code at https://prng.di.unimi.it/splitmix.c

package body AdaBee.Random
  with SPARK_Mode
is

   procedure SplitMix64
     (X : in out Unsigned_64; Value : out Unsigned_64)
   with Global => null, Post => Value /= 0;

   ----------------
   -- SplitMix64 --
   ----------------

   procedure SplitMix64
     (X : in out Unsigned_64; Value : out Unsigned_64)
   is
      Z : Unsigned_64;
   begin
      X := X + 16#9E37_79B9_7F4A_7C15#;

      --  Prevent zero from being output

      if X = 0 then
         X := 1;
      end if;

      Z := X;

      Z := (Z xor Shift_Right (Z, 30)) * 16#BF58_476D_1CE4_E5B9#;
      Z := (Z xor Shift_Right (Z, 27)) * 16#94D0_49BB_1331_11EB#;

      Value := Z xor Shift_Right (Z, 31);
   end SplitMix64;

   ----------------
   -- Initialize --
   ----------------

   procedure Initialize (S : out Generator; Seed : Unsigned_64) is
      Temp    : Unsigned_64;
      Value_1 : Unsigned_64;
      Value_2 : Unsigned_64;
   begin
      Temp := Seed;
      SplitMix64 (Temp, Value_1);
      SplitMix64 (Temp, Value_2);

      pragma Unreferenced (Temp);

      S :=
        [0 => Unsigned_32 (Value_1 and 16#FFFF_FFFF#),
         1 => Unsigned_32 (Shift_Right (Value_1, 32)),
         2 => Unsigned_32 (Value_2 and 16#FFFF_FFFF#),
         3 => Unsigned_32 (Shift_Right (Value_2, 32))];
   end Initialize;

   --------------------
   -- Get_Random_U32 --
   --------------------

   procedure Get_Random_U32
     (S : in out Generator; Value : out Unsigned_32)
   is
      T : Unsigned_32;
   begin
      Value := Rotate_Left (S (0) + S (3), 23) + S (0);
      T := Shift_Left (S (1), 9);

      S (2) := S (2) xor S (0);
      S (3) := S (3) xor S (1);
      S (1) := S (1) xor S (2);
      S (0) := S (0) xor S (3);

      S (2) := S (2) xor T;
      S (3) := Rotate_Left (S (3), 11);
   end Get_Random_U32;

end AdaBee.Random;
