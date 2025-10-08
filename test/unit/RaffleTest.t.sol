//SPDX-License-Identifier:MIT

pragma solidity ^0.8.24;

import {Test} from "chainlink-brownie-contracts/contracts/src/v0.8/vendor/forge-std/src/Test.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {Raffle} from "src/Raffle.sol";
import {HelperConfig} from "script/Helperconfig.s.sol";
import {Vm} from "lib/chainlink-brownie-contracts/contracts/src/v0.8/vendor/forge-std/src/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "lib/chainlink-brownie-contracts/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {CodeConstants} from "script/Helperconfig.s.sol";

contract RaffleTest is Test , CodeConstants {
    Raffle public raffle;
    HelperConfig public helperconfig;

    uint256 entrancefee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 keyHash;
    uint256 subscriptionId;
    uint32 callbackGasLimit;

    address public player = makeAddr("player");
    uint256 public constant STARTING_BALANCE = 10 ether;

    event RaffleEntered(address indexed player);
    event winnerPicked(address indexed winner);

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperconfig) = deployer.deployContract();
        HelperConfig.NetworkConfig memory config = helperconfig.getconfig();
        entrancefee = config.entrancefee;
        interval = config.interval;
        vrfCoordinator = config.vrfCoordinator;
        keyHash = config.keyHash;
        subscriptionId = config.subscriptionId;
        callbackGasLimit = config.callbackGasLimit;

        //Funding Account
        vm.deal(player, STARTING_BALANCE);
    }

    function testRaffleInitialisesInOpenState() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testRaffleRevertWhenDontPayEnough() public {
        //Arrange
        vm.prank(player);
        //Act/Assert
        vm.expectRevert(Raffle.Raffle__NotEnoughEthToEnterRaffle.selector);
        raffle.enterRaffle();
    }

    function testRaffleRecordsPlayerWhenEnter() public {
        vm.prank(player);
        raffle.enterRaffle{value: entrancefee}();
        address playerRecorded = raffle.getPlayers(0);
        assert(playerRecorded == player);
    }

    function testEnteringRaffleEmitEvents() public {
        //Arrange
        vm.prank(player);
        //Act
        vm.expectEmit(true, false, false, false);
        emit RaffleEntered(player);
        //Assert
        raffle.enterRaffle{value: entrancefee}();
    }

    //              MODIFIER DETAILS FOR TESTING'S               //

    modifier raffleEntered() {
        vm.prank(player);
        raffle.enterRaffle{value: entrancefee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    function testDontAllowPlayerWhileCalculating() public raffleEntered {
        //Arrange
        raffle.performUpkeep("");

        //Act/Assert
        vm.expectRevert(Raffle.Raffle__RaffleNotOpen.selector);
        vm.prank(player);
        raffle.enterRaffle{value: entrancefee}();
    }

    //CheckUpKeep

    function testCheckUpkeepReturnsFalseIfItHasNoEth() public {
        //Arrange
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        //Act
        (bool upkeepNeeded,) = raffle.checkUpkeep("");
        //Assert
        assert(!upkeepNeeded);
    }

    function testCheckUpkeepReturnsFalseIfRaffleNotOpen() public raffleEntered{
        //Arrange
        raffle.performUpkeep("");

        //Act
        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        //Assert
        assert(!upkeepNeeded);
    }

    //           PERFORM UPKEEP TESTING'S           //

    function testPerformUokeepOnlyRunsIfCheckUpkeepIsTrue() public raffleEntered{

        //Act/Assert
        raffle.performUpkeep("");
    }

    function testPerformanceUpkeepRevertsIfCheckUpkeepIsFalse() public {
        // Arrange
        uint256 currentBalance = address(raffle).balance;
        uint256 numPlayers = 0;
        Raffle.RaffleState rstate = raffle.getRaffleState();

        // Act/Assert
        vm.expectRevert(abi.encodeWithSelector(Raffle.upkeepNotNeeded.selector, currentBalance, numPlayers, rstate));
        raffle.performUpkeep("");
    }

    function testPerformUpkeepupdatesRaffleStateAndEmitsRequestId() public raffleEntered {
        //Arrange
        //Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        //Assert
        Raffle.RaffleState rafflestate = raffle.getRaffleState();
        assert(uint256(requestId) > 0);
        assert(uint256(rafflestate) == 1);
    }

    //         Fulfill Random Words Testing'S           //

    modifier skipFork() {
        if (block.chainid != LOCAL_CHAIN_ID) {
            return;
        }
        _;
    }

    function testFulfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep(uint256 randomRequestId) public raffleEntered skipFork {
        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(randomRequestId , address(raffle));
    }

    function testFulfillRandomWordsPicksAWinnerResetsAndSendsMoney() public raffleEntered skipFork {
        uint256 additionalEntrants = 4;
        uint256 startingIndex = 1;
        address expectWinner = address(1);

        for (uint256 i = startingIndex; i < startingIndex + additionalEntrants; i++) {
            address newPlayer = address(uint160(i));
            hoax(newPlayer, 1 ether);
            raffle.enterRaffle{value: entrancefee}();
        }   

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 winnerStartingBalance = expectWinner.balance;

        //Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(uint256(requestId), address(raffle));

        //Assert

        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState rafflestate = raffle.getRaffleState();
        uint256 winnerBalance = recentWinner.balance;
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 price = entrancefee * (additionalEntrants + 1);

        assert(recentWinner == expectWinner);
        assert(uint256(rafflestate) == 0);
        assert(winnerBalance == winnerStartingBalance + price);
        assert(endingTimeStamp > startingTimeStamp);
    }
}
