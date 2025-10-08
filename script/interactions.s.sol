// SPDX-License-Identifier: MIT

import {Script, console} from "chainlink-brownie-contracts/contracts/src/v0.8/vendor/forge-std/src/Script.sol";
import {HelperConfig} from "script/Helperconfig.s.sol";
import {VRFCoordinatorV2_5Mock} from
    "chainlink-brownie-contracts/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "test/unit/mocks/LinkToken.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";

pragma solidity ^0.8.24;

contract CreateSubscription is Script {
    function createsubscriptionusingconifg() public returns (uint256, address) {
        HelperConfig helperconfig = new HelperConfig();
        address vrfcoordinator = helperconfig.getconfig().vrfCoordinator;
        address account = helperconfig.getconfig().account;
        (uint256 subId,) = createSubscription(vrfcoordinator, account);
        return (subId, vrfcoordinator);
    }

    function createSubscription(address vrfcoordinator, address account) public returns (uint256, address) {
        console.log("Creating Subcription On Chain Id ", block.chainid);
        vm.startBroadcast(account);
        uint256 subId = VRFCoordinatorV2_5Mock(vrfcoordinator).createSubscription();
        vm.stopBroadcast();

        console.log("Your Subscription Id is: ", subId);
        console.log("Please Update the SubscriptionId in HelperConfig.s.sol");
        return (subId, vrfcoordinator);
    }

    function run() public {
        createsubscriptionusingconifg();
    }
}

contract FundSubscription is Script {
    uint256 public constant FUND_AMOUNT = 3 ether; // 3 link Token
    uint256 private constant LOCAL_CHAIN_ID = 31337;

    function fundsubscriptionusingconfig() public {
        HelperConfig helperconfig = new HelperConfig();
        address vrfcoordinator = helperconfig.getconfig().vrfCoordinator;
        uint256 subscriptionId = helperconfig.getconfig().subscriptionId;
        address linktoken = helperconfig.getconfig().link;
        address account = helperconfig.getconfig().account;
        fundsubscription(vrfcoordinator, subscriptionId, linktoken , account);
    }

    function fundsubscription(address vrfcoordinator, uint256 subscriptionId, address linktoken , address account) public {
        console.log("Funding Subcription ", subscriptionId);
        console.log("Using Vrf ", vrfcoordinator);
        console.log("On chain ", block.chainid);

        if (block.chainid == LOCAL_CHAIN_ID) {
            vm.startBroadcast(account);
            VRFCoordinatorV2_5Mock(vrfcoordinator).fundSubscription(subscriptionId, FUND_AMOUNT * 100);
            vm.stopBroadcast();
        } else {
            vm.startBroadcast(account);
            LinkToken(linktoken).transferAndCall(vrfcoordinator, FUND_AMOUNT, abi.encode(subscriptionId));
            vm.stopBroadcast();
        }
    }

    function run() public {
        fundsubscriptionusingconfig();
    }
}

contract AddConsumer is Script {
    function addConsumerUsingConfig(address mostRecentlyDeployed) public {
        HelperConfig helperconfig = new HelperConfig();
        address vrfcoordinator = helperconfig.getconfig().vrfCoordinator;
        uint256 subscriptionId = helperconfig.getconfig().subscriptionId;
        address account = helperconfig.getconfig().account;
        addConsumer(mostRecentlyDeployed, vrfcoordinator, subscriptionId , account);
    }

    function addConsumer(address contractToAddToVrf, address vrfcoordinator, uint256 subscriptionId , address account) public {
        console.log("Adding Consumer Contract ,", contractToAddToVrf);
        console.log("To VrfCoordinator ", vrfcoordinator);
        console.log("On Chain ", block.chainid);
        vm.startBroadcast(account);
        VRFCoordinatorV2_5Mock(vrfcoordinator).addConsumer(subscriptionId, contractToAddToVrf);
        vm.stopBroadcast();
    }

    function run() external {
        address mostRecentDeployed = DevOpsTools.get_most_recent_deployment("Raffle", block.chainid);
        addConsumerUsingConfig(mostRecentDeployed);
    }
}
