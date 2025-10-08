// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {Raffle, Raffle__SendMoreToEnterRaffle, Raffle__NotOpen} from "../../src/Raffle.sol";
import {DeployRaffle} from "../../script/DeployRaffle.s.sol";
import {HelperNetworkConfig} from "../../script/HelperNetworkConfig.s.sol";

contract RaffleTest is Test {
    Raffle public raffle;
    HelperNetworkConfig helperConfig;
    HelperNetworkConfig.NetowkrConfig networkConfig;
    address public VIJAY = makeAddr("VIJAY");
    address public SANJAY = makeAddr("SANJAY");
    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 keyhash;
    uint256 subscriptionId;
    uint32 callbackGasLimit;

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig, networkConfig) = deployer.deployContract();

        entranceFee = networkConfig.entranceFee;
        interval = networkConfig.interval;
        vrfCoordinator = networkConfig.vrfCoordinator;
        keyhash = networkConfig.keyhash;
        subscriptionId = networkConfig.subscriptionId;
        callbackGasLimit = networkConfig.callbackGasLimit;

        vm.deal(VIJAY, 10 ether);
        vm.deal(SANJAY, 10 ether);
    }

    function testRaffleInitializesInOpenState() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testRaffleRevertsWhenYouDontPayEnough() public {
        vm.prank(VIJAY);
        vm.expectRevert(Raffle__SendMoreToEnterRaffle.selector);
        raffle.enterRaffle();
    }

    function testRaffleRecordsPlayerWhenTheyEnter() public {
        vm.prank(VIJAY);

        raffle.enterRaffle{value: entranceFee}();

        assert(raffle.getPlayer(0) == VIJAY);
    }

    function testEnteringRaffleEmitsEvent() public {
        vm.prank(VIJAY);
        vm.expectEmit(true, false, false, false, address(raffle));
        emit Raffle.RaffleEntered(VIJAY);

        raffle.enterRaffle{value: entranceFee}();
    }

    function testDontAllowPlayersToEnterWhileRaffleIsCalculating() public {
        vm.prank(VIJAY);
        raffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        vm.expectRevert(Raffle__NotOpen.selector);
        vm.prank(SANJAY);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testCheckUpKeepReturnsFalseIfItHasNoBalance() public {
        vm.prank(VIJAY);
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        (bool updateKeepNeeded, ) = raffle.checkUpkeep("");

        assert(!updateKeepNeeded);
    }

    function testCheckUpKeepReturnsFalseIfIRaffleIsNotOpen() public {
        vm.prank(VIJAY);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        (bool updateKeepNeeded, ) = raffle.checkUpkeep("");

        assert(!updateKeepNeeded);
    }
}
