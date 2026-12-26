--
--  Copyright 2026 (C) Daniel King
--
--  SPDX-License-Identifier: Apache-2.0
--

with AdaBee.MAC.MLME.PIB.Device_List_Operations;
with AdaBee.MAC.MLME.PIB.Key_ID_Lookup_Operations;

package body AdaBee.MAC.MLME.PIB
  with SPARK_Mode
is

   use all type AdaBee.MAC.MLME.SAP.MLME_Confirm_Kind;
   use all type AdaBee.MAC.MLME.SAP.PIB_Attribute_Kind;
   use all type AdaBee.MAC.MLME.Security_Types.Key_ID_Lookup_Descriptor;

   -----------
   -- Reset --
   -----------

   procedure Reset is
   begin
      DB := (others => <>);
      Sec_DB := (others => <>);

      PHY.Set_CCA_Mode (PHY.ALOHA);
   end Reset;

   -----------------
   -- SET_Request --
   -----------------

   procedure SET_Request (Handle : in out SAP.Requests.Service_Handle) is

      function Is_SET_Request (Request : SAP.MLME_Request_Type) return Boolean
      is (Request.Kind = MLME_SET_Req and then SAP.Valid_Request (Request));

      procedure Process_Request
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      with
        Pre  =>
          Request.Kind = MLME_SET_Req
          and then SAP.Valid_Request (Request)
          and then not Confirm'Constrained,
        Post => SAP.Valid_Confirm (Request, Confirm);

      procedure Process_Request
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      is
      begin
         Confirm :=
           (Kind => MLME_SET_Cfm,
            SET  =>
              (PIB_Attribute => Request.SET.PIB_Attribute, Status => Success));

         case Request.SET.PIB_Attribute is
            when MAC_Auto_Request                    =>
               DB.MAC_Auto_Request := Request.SET.Auto_Request;

            when MAC_DSN                             =>
               DB.MAC_DSN := Request.SET.DSN;

            when MAC_Min_BE                          =>
               DB.MAC_Min_BE := Request.SET.Min_BE;

            when MAC_Max_BE                          =>
               DB.MAC_Max_BE := Request.SET.Max_BE;

            when MAC_Max_CSMA_Backoffs               =>
               DB.MAC_Max_CSMA_Backoffs := Request.SET.Max_CSMA_Backoffs;

            when MAC_Unit_Backoff_Period             =>
               DB.MAC_Unit_Backoff_Period := Request.SET.Unit_Backoff_Period;

            when MAC_Short_Address                   =>
               DB.MAC_Short_Address := Request.SET.Short_Address;

            when MAC_Max_Frame_Retries               =>
               DB.MAC_Max_Frame_Retries := Request.SET.Max_Frame_Retries;

            when MAC_PAN_ID                          =>
               DB.MAC_PAN_ID := Request.SET.PAN_ID;

            when MAC_Rx_On_When_Idle                 =>
               DB.MAC_Rx_On_When_Idle := Request.SET.Rx_On_When_Idle;

            when MAC_Security_Enabled                =>
               DB.MAC_Security_Enabled := Request.SET.Security_Enabled;

            when MAC_Coord_Extended_Address          =>
               DB.MAC_Coord_Extended_Address := Request.SET.Extended_Address;

            when MAC_Coord_Short_Address             =>
               DB.MAC_Coord_Short_Address := Request.SET.Short_Address;

            when PHY_CCA_Mode                        =>
               AdaBee.PHY.Set_CCA_Mode (Request.SET.CCA_Mode);

            when PHY_Tx_Power                        =>
               AdaBee.PHY.Set_Tx_Power (Request.SET.Tx_Power);

            when Sec_Key_ID_Lookup_List              =>
               Key_ID_Lookup_Operations.Process_SET_Sec_Key_ID_Lookup_List
                 (Request.SET, Confirm.SET);

            when Sec_Device_List                     =>
               Device_List_Operations.Process_SET_Sec_Device_List
                 (Request.SET, Confirm.SET);

            when Sec_Security_Level_List             =>
               PIB.Sec_DB.Sec_Security_Level_List
                 (Request.SET.Security_Level_Index) :=
                 Request.SET.Security_Level_Descriptor;

            when Sec_Frame_Counter                   =>
               Sec_DB.Sec_Frame_Counter := Request.SET.Frame_Counter;

            when Sec_Auto_Request_Security_Params    =>
               Sec_DB.Sec_Auto_Request_Security_Params :=
                 Request.SET.Security_Params;

            when Sec_Enhanced_Beacon_Security_Params =>
               Sec_DB.Sec_Enhanced_Beacon_Security_Params :=
                 Request.SET.Security_Params;

            when Sec_Beacon_Security_Params          =>
               Sec_DB.Sec_Beacon_Security_Params :=
                 Request.SET.Security_Params;

         end case;
      end Process_Request;

      procedure Process_Request is new
        SAP.Requests.Initialize_Confirm
          (Initialize    => Process_Request,
           Precondition  => Is_SET_Request,
           Postcondition => SAP.Valid_Confirm);

   begin
      Process_Request (Handle);
      SAP.Requests.Send_Confirm (Handle);
   end SET_Request;

   -----------------
   -- GET_Request --
   -----------------

   procedure GET_Request (Handle : in out SAP.Requests.Service_Handle) is

      function Is_GET_Request (Request : SAP.MLME_Request_Type) return Boolean
      is (Request.Kind = MLME_GET_Req);

      procedure Process_Request
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      with
        Pre  => Request.Kind = MLME_GET_Req and then not Confirm'Constrained,
        Post => SAP.Valid_Confirm (Request, Confirm);

      procedure Process_Request
        (Request : SAP.MLME_Request_Type; Confirm : out SAP.MLME_Confirm_Type)
      is
         CCA_Mode : AdaBee.PHY.CCA_Mode_Kind;
         Tx_Power : AdaBee.PHY.RF_Power_dBm;
      begin
         case Request.GET.PIB_Attribute is
            when MAC_Auto_Request                    =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_Auto_Request,
                     Status        => Success,
                     Auto_Request  => DB.MAC_Auto_Request));

            when MAC_DSN                             =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_DSN,
                     Status        => Success,
                     DSN           => DB.MAC_DSN));

            when MAC_Min_BE                          =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_Min_BE,
                     Status        => Success,
                     Min_BE        => DB.MAC_Min_BE));

            when MAC_Max_BE                          =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_Max_BE,
                     Status        => Success,
                     Max_BE        => DB.MAC_Max_BE));

            when MAC_Max_CSMA_Backoffs               =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute     => MAC_Max_CSMA_Backoffs,
                     Status            => Success,
                     Max_CSMA_Backoffs => DB.MAC_Max_CSMA_Backoffs));

            when MAC_Unit_Backoff_Period             =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute       => MAC_Unit_Backoff_Period,
                     Status              => Success,
                     Unit_Backoff_Period => DB.MAC_Unit_Backoff_Period));

            when MAC_Short_Address                   =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_Short_Address,
                     Status        => Success,
                     Short_Address => DB.MAC_Short_Address));

            when MAC_Extended_Address                =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute    => MAC_Extended_Address,
                     Status           => Success,
                     Extended_Address => MAC_Extended_Address));

            when MAC_Max_Frame_Retries               =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute     => MAC_Max_Frame_Retries,
                     Status            => Success,
                     Max_Frame_Retries => DB.MAC_Max_Frame_Retries));

            when MAC_PAN_ID                          =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_PAN_ID,
                     Status        => Success,
                     PAN_ID        => DB.MAC_PAN_ID));

            when MAC_Rx_On_When_Idle                 =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute   => MAC_Rx_On_When_Idle,
                     Status          => Success,
                     Rx_On_When_Idle => DB.MAC_Rx_On_When_Idle));

            when MAC_Security_Enabled                =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute    => MAC_Security_Enabled,
                     Status           => Success,
                     Security_Enabled => DB.MAC_Security_Enabled));

            when MAC_Coord_Extended_Address          =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute    => MAC_Coord_Extended_Address,
                     Status           => Success,
                     Extended_Address => DB.MAC_Coord_Extended_Address));

            when MAC_Coord_Short_Address             =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => MAC_Coord_Short_Address,
                     Status        => Success,
                     Short_Address => DB.MAC_Coord_Short_Address));

            when PHY_CCA_Mode                        =>
               CCA_Mode := AdaBee.PHY.Get_CCA_Mode;

               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => PHY_CCA_Mode,
                     Status        => Success,
                     CCA_Mode      => CCA_Mode));

            when PHY_Tx_Power                        =>
               Tx_Power := AdaBee.PHY.Get_Tx_Power;

               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => PHY_Tx_Power,
                     Status        => Success,
                     Tx_Power      => Tx_Power));

            when Sec_Key_ID_Lookup_List              =>
               Confirm := (Kind => MLME_GET_Cfm, GET => <>);
               Key_ID_Lookup_Operations.Process_GET_Sec_Key_ID_Lookup_List
                 (Request.GET, Confirm.GET);

            when Sec_Device_List                     =>
               Confirm := (Kind => MLME_GET_Cfm, GET => <>);
               Device_List_Operations.Process_GET_Sec_Device_List
                 (Request.GET, Confirm.GET);

            when Sec_Security_Level_List             =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute             => Sec_Security_Level_List,
                     Status                    => Success,
                     Security_Level_Descriptor =>
                       PIB.Sec_DB.Sec_Security_Level_List
                         (Request.GET.Security_Level_Index)));

            when Sec_Frame_Counter                   =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute => Sec_Frame_Counter,
                     Status        => Success,
                     Frame_Counter => Sec_DB.Sec_Frame_Counter));

            when Sec_Auto_Request_Security_Params    =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute   => Sec_Auto_Request_Security_Params,
                     Status          => Success,
                     Security_Params =>
                       Sec_DB.Sec_Auto_Request_Security_Params));

            when Sec_Enhanced_Beacon_Security_Params =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute   => Sec_Enhanced_Beacon_Security_Params,
                     Status          => Success,
                     Security_Params =>
                       Sec_DB.Sec_Enhanced_Beacon_Security_Params));

            when Sec_Beacon_Security_Params          =>
               Confirm :=
                 (Kind => MLME_GET_Cfm,
                  GET  =>
                    (PIB_Attribute   => Sec_Beacon_Security_Params,
                     Status          => Success,
                     Security_Params => Sec_DB.Sec_Beacon_Security_Params));

         end case;
      end Process_Request;

      procedure Process_Request is new
        SAP.Requests.Initialize_Confirm
          (Initialize    => Process_Request,
           Precondition  => Is_GET_Request,
           Postcondition => SAP.Valid_Confirm);

   begin
      Process_Request (Handle);
      SAP.Requests.Send_Confirm (Handle);
   end GET_Request;

end AdaBee.MAC.MLME.PIB;
