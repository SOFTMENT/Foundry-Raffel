// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/Test.sol";
import {Raffle} from "../src/Raffle.sol";
import {HelperNetworkConfig, CodeConstants} from "./HelperNetworkConfig.s.sol";

import {VRFCoordinatorMock} from "../script/VRFCoordinatorMock.s.sol";
import {IVRFCoordinatorV2Plus} from "@chainlink1/contracts/src/v0.8/vrf/dev/interfaces/IVRFCoordinatorV2Plus.sol";
import {LinkToken} from "../test/mocks/LinkToken.sol";

contract DeployRaffle is Script, CodeConstants {
    uint96 public constant FUND_AMOUNT = 6 ether;

    function run() public {
        deployContract();
    }

    function deployContract()
        public
        returns (
            Raffle,
            HelperNetworkConfig,
            HelperNetworkConfig.NetowkrConfig memory
        )
    {
        HelperNetworkConfig helperConfig = new HelperNetworkConfig();
        HelperNetworkConfig.NetowkrConfig memory networkConfig = helperConfig
            .getChainIdToNetwork(block.chainid);

        vm.startBroadcast();

        uint256 subIdToPass = networkConfig.subscriptionId;
        if (block.chainid == LOCAL_CHAIN_ID) {
            // Local: Pre-create/fund mock (simulation safe)
            if (subIdToPass == 0) {
                subIdToPass = VRFCoordinatorMock(networkConfig.vrfCoordinator)
                    .createSubscription();
                VRFCoordinatorMock(networkConfig.vrfCoordinator)
                    .fundSubscription(subIdToPass, FUND_AMOUNT);
            }
        } else if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
            subIdToPass = 0; // Triggers auto-create/add in Raffle constructor
        } else {
            revert("Unsupported chain");
        }

        // Deploy Raffle (auto-creates/adds consumer if subId=0; pass link param)
        Raffle raffle = new Raffle(
            networkConfig.entranceFee,
            networkConfig.interval,
            networkConfig.vrfCoordinator,
            networkConfig.keyhash,
            subIdToPass,
            networkConfig.callbackGasLimit
        );

        // Fund: Transfer LINK to Raffle, then call fundSubscription (internal transferAndCall)
        if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
            LinkToken(networkConfig.link).transfer(
                address(raffle),
                FUND_AMOUNT
            );
            raffle.fundSubscription(FUND_AMOUNT); // NEW: Calls from Raffle context
        }

        // Local: Manual add consumer (mainnet: done in constructor)
        if (block.chainid == LOCAL_CHAIN_ID) {
            VRFCoordinatorMock(networkConfig.vrfCoordinator).addConsumer(
                uint64(subIdToPass),
                address(raffle)
            );
        }

        vm.stopBroadcast();

        console2.log("Raffle deployed at:", address(raffle));
        console2.log("Fake SubId:", raffle.i_subscriptionId());

        return (raffle, helperConfig, networkConfig);
    }
}
