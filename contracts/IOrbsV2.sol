// SPDX-License-Identifier: MIT

pragma solidity ^0.8.0;

/// @title Minimal interfaces of the deployed Orbs PoS V2 contracts used by StakingMigrationContract.
/// @dev Source: https://github.com/orbs-network/orbs-ethereum-contracts-v2 and
/// https://github.com/orbs-network/orbs-staking-contract

/// @dev The Orbs PoS V2 contract registry (Ethereum: 0xD859701C81119aB12A1e62AF6270aD2AE05c7AB3).
interface IContractRegistry {
    function getContract(string calldata contractName) external view returns (address);
}

/// @dev The Orbs PoS V2 Delegations contract, resolved from the registry as "delegations".
interface IDelegations {
    /// @dev Re-syncs the delegation contract's record of addr's stake with the staking contract.
    function refreshStake(address addr) external;

    /// @return delegation the address addr delegates to
    /// @return delegatorStake addr's stake as recorded by the Delegations contract
    function getDelegationInfo(address addr) external view returns (address delegation, uint256 delegatorStake);
}

/// @dev The main Orbs staking contract.
interface IStakingContract {
    function getStakeBalanceOf(address stakeOwner) external view returns (uint256);
}
