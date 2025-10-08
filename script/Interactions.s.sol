// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/Test.sol";
import {LinkToken} from "../test/mocks/LinkToken.sol";
import {Vm} from "forge-std/Vm.sol";
import {HelperNetworkConfig, CodeConstants} from "../script/HelperNetworkConfig.s.sol";
import {VRFCoordinatorMock} from "../script/VRFCoordinatorMock.s.sol";

import {IVRFCoordinatorV2Plus} from "@chainlink1/contracts/src/v0.8/vrf/dev/interfaces/IVRFCoordinatorV2Plus.sol";

contract CreateSubscriptionContract is Script, CodeConstants {
    function createSubscriptionUsingConfig()
        public
        returns (address vrf, uint256 subid)
    {
        HelperNetworkConfig config = new HelperNetworkConfig();
        address vrfcoordinator = config
            .getChainIdToNetwork(block.chainid)
            .vrfCoordinator;
        uint256 subId = createSubscription(vrfcoordinator);

        return (vrfcoordinator, subId);
    }

    function run() public {
        createSubscriptionUsingConfig();
    }

    function createSubscription(address vrf) public returns (uint256) {
        vm.startBroadcast();
        uint256 subid = 0;

        if (block.chainid == LOCAL_CHAIN_ID) {
            subid = VRFCoordinatorMock(vrf).createSubscription();
        } else if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
            /**
             *
             * @dev  IVRFCoordinatorV2Plus(vrfCoordinator).createSubscription();
             * is not necessarily the actual subscription ID created on the VRF Dashboard.
             * This is because the returned value comes from a simulated execution before the transaction is confirmed on-chain.
             * Foundry simulates the return value before the transaction is mined,
             * which can result in a discrepancy between the simulated value and the actual on-chain value.
             */
            subid = IVRFCoordinatorV2Plus(vrf).createSubscription();
        } else {
            revert("Unsupported chain");
        }
        vm.stopBroadcast();

        return subid;
    }
}

contract FundSubscription is Script, CodeConstants {
    uint96 public constant FUND_AMOUNT = 3 ether;

    function fundSubscriptionUsingConfig() public {
        HelperNetworkConfig config = new HelperNetworkConfig();
        address vrfcoordinator = config
            .getChainIdToNetwork(block.chainid)
            .vrfCoordinator;
        uint256 subId = config
            .getChainIdToNetwork(block.chainid)
            .subscriptionId;

        address linkToken = config.getChainIdToNetwork(block.chainid).link;

        fundSubscription(vrfcoordinator, subId, linkToken);
    }

    function run() public {
        fundSubscriptionUsingConfig();
    }

    function fundSubscription(
        address vrfCoordinator,
        uint256 subId,
        address linkToken
    ) public {
        if (block.chainid == LOCAL_CHAIN_ID) {
            vm.startBroadcast();
            VRFCoordinatorMock(vrfCoordinator).fundSubscription(
                subId,
                FUND_AMOUNT
            );
            vm.stopBroadcast();
        } else {
            vm.startBroadcast();
            LinkToken(linkToken).transferAndCall(
                vrfCoordinator,
                FUND_AMOUNT,
                abi.encode(subId)
            );
            vm.stopBroadcast();
        }
    }
}

contract AddConsumer is Script, CodeConstants {
    function addConsumer(
        address contractTOAddToVrf,
        address vrf,
        uint256 subId
    ) public {
        if (block.chainid == LOCAL_CHAIN_ID) {
            VRFCoordinatorMock(vrf).addConsumer(
                uint64(subId),
                contractTOAddToVrf
            );
        } else if (block.chainid == ETH_SEPOLIA_CHAIN_ID) {
            IVRFCoordinatorV2Plus(vrf).addConsumer(subId, contractTOAddToVrf);
        } else {
            revert("Unsupported chain");
        }
    }
}
