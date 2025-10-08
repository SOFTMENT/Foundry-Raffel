// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/Test.sol";
import {Raffle} from "../src/Raffle.sol";
import {HelperNetworkConfig, CodeConstants} from "./HelperNetworkConfig.s.sol";
import {Vm} from "forge-std/Vm.sol";

import {VRFCoordinatorMock} from "../script/VRFCoordinatorMock.s.sol";
import {IVRFCoordinatorV2Plus} from "@chainlink1/contracts/src/v0.8/vrf/dev/interfaces/IVRFCoordinatorV2Plus.sol";
import {LinkToken} from "../test/mocks/LinkToken.sol";

contract DeployRaffle is Script, CodeConstants {
    uint96 public constant FUND_AMOUNT = 3 ether;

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
        if (networkConfig.subscriptionId == 0) {
            if (block.chainid == LOCAL_CHAIN_ID) {
                networkConfig.subscriptionId = VRFCoordinatorMock(
                    networkConfig.vrfCoordinator
                ).createSubscription();

                VRFCoordinatorMock(networkConfig.vrfCoordinator)
                    .fundSubscription(
                        networkConfig.subscriptionId,
                        FUND_AMOUNT
                    );
            } else if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
                /**
                 *
                 * @dev  IVRFCoordinatorV2Plus(vrfCoordinator).createSubscription();
                 * is not necessarily the actual subscription ID created on the VRF Dashboard.
                 * This is because the returned value comes from a simulated execution before the transaction is confirmed on-chain.
                 * Foundry simulates the return value before the transaction is mined,
                 * which can result in a discrepancy between the simulated value and the actual on-chain value.
                 */

                uint256 subid1 = IVRFCoordinatorV2Plus(
                    networkConfig.vrfCoordinator
                ).createSubscription();

                networkConfig.subscriptionId = subid1;

                // LinkToken(networkConfig.link).transferAndCall(
                //     networkConfig.vrfCoordinator,
                //     FUND_AMOUNT,
                //     abi.encode(networkConfig.subscriptionId)
                // );
            } else {
                revert("Unsupported chain");
            }
        }

        Raffle raffle = new Raffle(
            networkConfig.entranceFee,
            networkConfig.interval,
            networkConfig.vrfCoordinator,
            networkConfig.keyhash,
            networkConfig.subscriptionId,
            networkConfig.callbackGasLimit
        );

        if (block.chainid == LOCAL_CHAIN_ID) {
            VRFCoordinatorMock(networkConfig.vrfCoordinator).addConsumer(
                uint64(networkConfig.subscriptionId),
                address(raffle)
            );
        } else if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
            IVRFCoordinatorV2Plus(networkConfig.vrfCoordinator).addConsumer(
                networkConfig.subscriptionId,
                address(raffle)
            );
        } else {
            revert("Unsupported chain");
        }
        vm.stopBroadcast();

        return (raffle, helperConfig, networkConfig);
    }
}
