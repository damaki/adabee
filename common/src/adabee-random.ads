--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

--  Pseudorandom number generation.
--
--  This is NOT a cryptographically secure random number generator (CSRNG);
--  it must NOT be used for cryptographic purposes.

package AdaBee.Random
  with SPARK_Mode, Always_Terminates
is
   use Interfaces;

   type Generator is private;

   procedure Initialize (S : out Generator; Seed : Unsigned_64)
   with Global => null;
   --  Initialize the random number generator with the specified seed.

   procedure Get_Random_U32
     (S : in out Generator; Value : out Unsigned_32)
   with Global => null;
   --  Get a random 32-bit value.

private

   type Generator is array (Natural range 0 .. 3) of Unsigned_32
   with Predicate => Generator /= [0, 0, 0, 0];

end AdaBee.Random;
