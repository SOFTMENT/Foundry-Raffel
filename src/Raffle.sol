// SPDX-License-Identifier: MIT

// Layout of Contract:
// version
// imports
// errors
// interfaces, libraries, contracts
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// internal & private view & pure functions
// external & public view & pure functions

pragma solidity 0.8.30;
import {LinkToken} from "../test/mocks/LinkToken.sol";
import {VRFConsumerBaseV2Plus} from "@chainlink1/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink1/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";
import {IVRFCoordinatorV2Plus} from "@chainlink1/contracts/src/v0.8/vrf/dev/interfaces/IVRFCoordinatorV2Plus.sol";
error Raffle__SendMoreToEnterRaffle();
error Raffle__TransferFailed();
error Raffle__NotOpen();

/**
 * @title Raffle Contract
 * @author Vijay Rathore
 * @notice This contract is for creating a sample raffle.
 * @dev Implement chainlink VRFv2.5
 */

contract Raffle is VRFConsumerBaseV2Plus {
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    uint256 private immutable i_entranceFee;
    address payable[] private s_players;
    uint256 private immutable i_interval;
    uint256 private s_lastTimestamp;
    bytes32 immutable i_keyHash;
    uint256 immutable s_subscriptionId;
    uint16 constant REQUEST_CONFIRMATION = 3;
    uint32 immutable i_callbackGasLimit;
    uint32 constant NUM_WORDS = 1;
    address payable s_recentWinner;
    RaffleState s_raffleState;
    /* Events */
    event RaffleEntered(address indexed player);
    event WinnerPicked(address indexed winner);
    uint256 public immutable i_subscriptionId;
    IVRFCoordinatorV2Plus immutable i_vrfCoordinator;

    constructor(
        uint256 entranceFee,
        uint256 interval,
        address vrfCoordinator,
        bytes32 keyhash,
        uint256 subscriptionId,
        uint32 callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        i_entranceFee = entranceFee;
        i_interval = interval;
        s_lastTimestamp = block.timestamp;
        i_keyHash = keyhash;
        s_subscriptionId = subscriptionId;
        i_callbackGasLimit = callbackGasLimit;
        s_raffleState = RaffleState.OPEN;
        i_subscriptionId = subscriptionId;
        i_vrfCoordinator = IVRFCoordinatorV2Plus(vrfCoordinator);
        if (subscriptionId == 0) {
            i_subscriptionId = IVRFCoordinatorV2Plus(vrfCoordinator)
                .createSubscription();
            IVRFCoordinatorV2Plus(vrfCoordinator).addConsumer(
                i_subscriptionId,
                address(this)
            );
        }
    }

    function fundSubscription(uint96 amount) external {
        LinkToken(0x779877A7B0D9E8603169DdbD7836e478b4624789).transferAndCall(
            address(i_vrfCoordinator),
            amount,
            abi.encode(i_subscriptionId)
        );
    }

    function enterRaffle() external payable {
        require(msg.value >= i_entranceFee, Raffle__SendMoreToEnterRaffle());
        require(s_raffleState == RaffleState.OPEN, Raffle__NotOpen());
        s_players.push(payable(msg.sender));
        emit RaffleEntered(msg.sender);
    }

    /**
     * @dev This is the function that the chainlink nodes will call to see
     * if the lottery is ready to have a winner picked.
     * The following should be true in ordern for upkeepNeeded to be true:
     * 1. The time interval has passed between raffle runs
     * 2. The lottery is open
     * 3. The contract has ETH
     * 4. Implicitly, your subscription has LINK.
     * @param - ignored
     * @return upkeepNeeded - true if it's time to restart the lottery
     * @return - ignored
     */

    function checkUpkeep(
        bytes memory /* checkData */
    )
        external
        view
        returns (bool upkeepNeeded, bytes memory /* performData */)
    {
        bool isTimePassed = block.timestamp - s_lastTimestamp > i_interval;
        bool haveEth = address(this).balance > 0;
        bool isOpen = RaffleState.OPEN == s_raffleState;
        bool hasPlayers = s_players.length > 0;

        upkeepNeeded = isTimePassed && haveEth && isOpen && hasPlayers;
        return (upkeepNeeded, "0x0");
    }

    function performUpkeep(bytes calldata /* performData */) external {
        (bool upkeepNeeded, ) = this.checkUpkeep("");
        if (!upkeepNeeded) {
            revert();
        }
        pickWinner();
    }

    function pickWinner() private {
        s_raffleState = RaffleState.CALCULATING;
        s_vrfCoordinator.requestRandomWords(
            VRFV2PlusClient.RandomWordsRequest({
                keyHash: i_keyHash,
                subId: s_subscriptionId,
                requestConfirmations: REQUEST_CONFIRMATION,
                callbackGasLimit: i_callbackGasLimit,
                numWords: NUM_WORDS,
                extraArgs: VRFV2PlusClient._argsToBytes(
                    VRFV2PlusClient.ExtraArgsV1({nativePayment: false})
                )
            })
        );
    }

    function getEntranceFee() public view returns (uint256) {
        return i_entranceFee;
    }

    function getRaffleState() external view returns (RaffleState) {
        return s_raffleState;
    }

    function getPlayer(uint256 indexOfPlayer) external view returns (address) {
        return s_players[indexOfPlayer];
    }

    function fulfillRandomWords(
        uint256 /* requestId */,
        uint256[] calldata randomWords
    ) internal virtual override {
        uint256 indexOfWinner = randomWords[0] % s_players.length;
        address payable recentWinner = s_players[indexOfWinner];
        s_recentWinner = recentWinner;
        s_raffleState = RaffleState.OPEN;
        s_players = new address payable[](0);
        s_lastTimestamp = block.timestamp;
        emit WinnerPicked(s_recentWinner);
        (bool success, ) = recentWinner.call{value: address(this).balance}("");
        if (!success) {
            revert Raffle__TransferFailed();
        }
    }
}
