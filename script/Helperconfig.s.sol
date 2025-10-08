//SPDX-License-Identifier:MIT

pragma solidity ^0.8.24;

import {Script} from "chainlink-brownie-contracts/contracts/src/v0.8/vendor/forge-std/src/Script.sol";
import {VRFCoordinatorV2_5Mock} from
    "chainlink-brownie-contracts/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "test/unit/mocks/LinkToken.sol";

abstract contract CodeConstants {
    //Mock Data
    uint96 public mockBaseFee = 0.25 ether;
    uint96 public mockGasFee = 1e9;
    //LINK / ETH Rate
    int256 public mockWeiPerUnitLink = 4e15;

    uint256 public constant ETH_SEPOLIA_CHAIN_ID = 11155111;
    uint256 public constant LOCAL_CHAIN_ID = 31337;
}

contract HelperConfig is CodeConstants, Script {
    error HelperConfig__InValidChainId();

    struct NetworkConfig {
        uint256 entrancefee;
        uint256 interval;
        address vrfCoordinator;
        bytes32 keyHash;
        uint256 subscriptionId;
        uint32 callbackGasLimit;
        address link;
        address account;
    }

    NetworkConfig public localnetworkconfig;
    mapping(uint256 chainid => NetworkConfig) public networkconfigs;

    constructor() {
        networkconfigs[ETH_SEPOLIA_CHAIN_ID] = getSepoliaEthConfig();
    }

    function getConfigByChainId(uint256 chainId) public returns (NetworkConfig memory) {
        if (networkconfigs[chainId].vrfCoordinator != address(0)) {
            return networkconfigs[chainId];
        } else if (chainId == LOCAL_CHAIN_ID) {
            return getAnvilEthConfig();
        } else {
            revert HelperConfig__InValidChainId();
        }
    }

    function getconfig() public returns (NetworkConfig memory) {
        return getConfigByChainId(block.chainid);
    }

    function getSepoliaEthConfig() public pure returns (NetworkConfig memory) {
        return NetworkConfig({
            entrancefee: 0.01 ether, //1e16 Ether
            interval: 30, //30 Seconds
            vrfCoordinator: 0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B,
            keyHash: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae,
            callbackGasLimit: 500000, //5,00,000 Gas
            subscriptionId: 0,
            link: 0x779877A7B0D9E8603169DdbD7836e478b4624789,
            account: 0x4c3cD31e86faA64b8D29E01E3C7D9320BA9C1d8D
        });
    }

    function getAnvilEthConfig() public returns (NetworkConfig memory) {
        if (localnetworkconfig.vrfCoordinator != address(0)) {
            return localnetworkconfig;
        }

        vm.startBroadcast();
        VRFCoordinatorV2_5Mock vrfCoordinatorMock =
            new VRFCoordinatorV2_5Mock(mockBaseFee, mockGasFee, mockWeiPerUnitLink);
        LinkToken linktoken = new LinkToken();
        vm.stopBroadcast();

        localnetworkconfig = NetworkConfig({
            entrancefee: 0.01 ether, //1e16 Ether
            interval: 30, //30 Seconds
            vrfCoordinator: address(vrfCoordinatorMock),
            keyHash: 0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae,
            callbackGasLimit: 500000, //5,00,000 Gas
            subscriptionId: 0,
            link: address(linktoken),
            account: 0x1804c8AB1F12E6bbf3894d4083f33e07309d1f38
        });
        return localnetworkconfig;
    }
}
