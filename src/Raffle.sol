//SPDX-License-Identifier:MIT

pragma solidity ^0.8.24;

/**
 * @title Raffle Contract
 * @author Siddharth
 * @notice This Simple Contract Is For Simple Raffle Functionality
 * @dev Implements The Chainlink VRF Function For Randomness
 */
import {VRFConsumerBaseV2Plus} from "chainlink-brownie-contracts/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "chainlink-brownie-contracts/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";

contract Raffle is VRFConsumerBaseV2Plus {
    /*Custom Error's*/
    error Raffle__NotEnoughEthToEnterRaffle();
    error Raffle__RaffleNotOpen();
    error Transaction_Failed();
    error upkeepNotNeeded(uint256 balance, uint256 length, uint256 raffleState);

    /*Type Declaration*/
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    /* Global Variables*/
    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint32 private constant NUM_WORDS = 2;
    uint256 private immutable ENTRANCE_FEES;
    uint256 private immutable INTERVAL;
    bytes32 private immutable KEY_HASH;
    uint256 private immutable SUBSCRIPTION_ID;
    uint32 private immutable CALLBACK_GAS_LIMIT;
    address private recentWinner;
    uint256 private lastTimestamp;
    address payable[] private players;
    RaffleState private raffleState;

    /*Events */
    event RaffleEntered(address indexed player);
    event winnerPicked(address indexed winner);
    event RequestedRaffleWinner(uint256 indexed requestId);

    constructor(
        uint256 entrancefee,
        uint256 interval,
        address vrfCoordinator,
        bytes32 keyHash,
        uint256 subscriptionId,
        uint32 callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        ENTRANCE_FEES = entrancefee;
        INTERVAL = interval;
        KEY_HASH = keyHash;
        SUBSCRIPTION_ID = subscriptionId;
        CALLBACK_GAS_LIMIT = callbackGasLimit;

        lastTimestamp = block.timestamp;
        raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {
        if (msg.value < ENTRANCE_FEES) {
            revert Raffle__NotEnoughEthToEnterRaffle();
        }

        if (raffleState != RaffleState.OPEN) {
            revert Raffle__RaffleNotOpen();
        }

        players.push(payable(msg.sender));
        emit RaffleEntered(msg.sender);
    }

    function checkUpkeep(bytes memory /* checkData */ )
        public
        view
        returns (bool upkeepNeeded, bytes memory /* performData */ )
    {
        bool hasTimePasses = (block.timestamp - lastTimestamp >= INTERVAL);
        bool isOpen = raffleState == RaffleState.OPEN;
        bool hasBalance = address(this).balance > 0;
        bool hasPlayers = players.length > 0;
        upkeepNeeded = hasTimePasses && isOpen && hasBalance && hasPlayers;
        return (upkeepNeeded, hex"");
    }

    function performUpkeep(bytes calldata /* performData */ ) external payable {
        //Check To See If Enough Time Passed
        (bool upkeepNeeded,) = checkUpkeep("");
        if (!upkeepNeeded) {
            revert upkeepNotNeeded(address(this).balance, players.length, uint256(raffleState));
        }

        raffleState = RaffleState.CALCULATING;
        VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient.RandomWordsRequest({
            keyHash: KEY_HASH,
            subId: SUBSCRIPTION_ID,
            requestConfirmations: REQUEST_CONFIRMATIONS,
            callbackGasLimit: CALLBACK_GAS_LIMIT,
            numWords: NUM_WORDS,
            extraArgs: VRFV2PlusClient._argsToBytes(VRFV2PlusClient.ExtraArgsV1({nativePayment: false}))
        });

        uint256 requestId = s_vrfCoordinator.requestRandomWords(request);
        emit RequestedRaffleWinner(requestId);
    }

    function fulfillRandomWords(uint256, /*requestId*/ uint256[] calldata randomWords) internal override {
        //Effect (Internal Contract State)
        uint256 indexOfWinner = randomWords[0] % players.length;
        address payable winner = players[indexOfWinner];
        recentWinner = winner;

        raffleState = RaffleState.OPEN;
        players = new address payable[](0);
        lastTimestamp = block.timestamp;
        emit winnerPicked(recentWinner);

        //Interactions (External Contract Interactions)
        (bool success,) = recentWinner.call{value: address(this).balance}("");
        if (!success) {
            revert Transaction_Failed();
        }
    }

    /*Getter Functions*/
    function getEntranceFee() external view returns (uint256) {
        return ENTRANCE_FEES;
    }

    function getRaffleState() external view returns (RaffleState) {
        return raffleState;
    }

    function getPlayers(uint256 indexofPlayers) external view returns (address) {
        return players[indexofPlayers];
    }

    function getLastTimeStamp() external view returns (uint256) {
        return lastTimestamp;
    }

    function getRecentWinner() external view returns (address) {
        return recentWinner;
    }
}
