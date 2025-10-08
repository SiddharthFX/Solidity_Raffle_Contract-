//SPDX-License-Identifier:MIT

pragma solidity ^0.8.24;

import {Script} from "chainlink-brownie-contracts/contracts/src/v0.8/vendor/forge-std/src/Script.sol";
import {Raffle} from "src/Raffle.sol";
import {HelperConfig} from "script/Helperconfig.s.sol";
import {CreateSubscription, FundSubscription, AddConsumer} from "script/interactions.s.sol";

contract DeployRaffle is Script {
    function run() public {
        deployContract();
    }

    function deployContract() public returns (Raffle, HelperConfig) {
        HelperConfig helperconfig = new HelperConfig();
        HelperConfig.NetworkConfig memory config = helperconfig.getconfig();

        if (config.subscriptionId == 0) {
            //Create Subscription
            CreateSubscription createsubscription = new CreateSubscription();
            (config.subscriptionId, config.vrfCoordinator) =
                createsubscription.createSubscription(config.vrfCoordinator , config.account);

            FundSubscription fundSubscription = new FundSubscription();
            fundSubscription.fundsubscription(config.vrfCoordinator, config.subscriptionId, config.link , config.account);
        }

        vm.startBroadcast(config.account);
        Raffle raffle = new Raffle(
            config.entrancefee,
            config.interval,
            config.vrfCoordinator,
            config.keyHash,
            config.subscriptionId,
            config.callbackGasLimit
        );
        vm.stopBroadcast();

        AddConsumer addconsumer = new AddConsumer();
        addconsumer.addConsumer(address(raffle), config.vrfCoordinator, config.subscriptionId , config.account);

        return (raffle, helperconfig);
    }
}
