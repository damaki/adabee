--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--
pragma Profile (Jorvik);
pragma Partition_Elaboration_Policy (Sequential);

private with AdaBee.Hardware_Entropy;

--  This is the root package for the MAC Layer Management Entity (MLME).
--
--  The MLME provides the service interfaces to the next higher layer, and
--  interfaces with the PHY to realize those services. The MLME services can be
--  invoked via the MLME-SAP. The MLME-SAP interface is based on Service
--  Primitives (request, confirm, indication, and response primitives) as
--  defined in IEEE 802.15.4-2024. Services can be invoked by sending a
--  request to the MLME-SAP, defined in package `AdaBee.MAC.MLME.SAP.Requests`.

package AdaBee.MAC.MLME
  with
    SPARK_Mode,
    Always_Terminates,
    Abstract_State =>
      (PIB_Attributes_Data,
      MAC_Metrics,
      MLME_RNG,
      CSMA_CA_State),
    Initializes    => (PIB_Attributes_Data, MAC_Metrics, CSMA_CA_State)
is

private

   procedure Initialize_RNG
   with
     Global =>
       (Output => MLME_RNG, In_Out => AdaBee.Hardware_Entropy.Entropy_Source);
   --  Initialize the MLME_RNG abstract state

end AdaBee.MAC.MLME;
