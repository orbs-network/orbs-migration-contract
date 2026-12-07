// SPDX-License-Identifier: MIT

pragma solidity ^0.8.0;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IMigratableStakingContract} from "./IMigratableStakingContract.sol";
import {IContractRegistry, IDelegations, IStakingContract} from "./IOrbsV2.sol";

/// @title Orbs staking migration smart contract.
contract StakingMigrationContract is IMigratableStakingContract {
    using SafeERC20 for IERC20;

    // The address of the ORBS token.
    IERC20 public immutable token;

    address public immutable stakeOwner;
    address public immutable destAddress;
    address public immutable stakingContractAddress;
    uint256 public immutable cooldownExpiry;
    // The Orbs PoS V2 contract registry, used to resolve the current Delegations contract.
    IContractRegistry public immutable contractRegistry;

    event TokensRecovered(address indexed stakeOwner, address destAddress, uint256 amount);

    /// @dev Initializes the migration contract.
    /// @param _stakeOwner address The original address which staked the tokens
    /// @param _destAddress address The target address for the tokens after recovery
    /// tokens back to their owners.
    /// @param _cooldownDays uint8 The period (in days) between a stake owner's request to stop staking and being
    /// able to withdraw them.
    /// @param _token IERC20 The address of the ORBS token.
    /// @param _contractRegistry IContractRegistry The Orbs PoS V2 contract registry of this chain, used to resolve
    /// the Delegations contract whose record of the stake owner must be synced on migration.
    constructor(
        IERC20 _token,
        address _stakeOwner,
        address _destAddress,
        address _stakingContractAddress,
        uint8 _cooldownDays,
        IContractRegistry _contractRegistry
    ) {
        require(address(_token) != address(0), "null address token");
        require(_stakeOwner != address(0), "null address stakeOwner");
        require(_destAddress != address(0), "null address destAddress");
        require(_stakingContractAddress != address(0), "null address stakingContract");
        require(address(_contractRegistry) != address(0), "null address contractRegistry");
        token = _token;
        stakeOwner = _stakeOwner;
        destAddress = _destAddress;
        stakingContractAddress = _stakingContractAddress;
        contractRegistry = _contractRegistry;
        // set cooldown
        cooldownExpiry = block.timestamp + (_cooldownDays * 1 days);
    }

    /// @dev Migrates ORBS tokens on behalf of msg.sender.
    /// @param _stakeOwner address The specified stake owner.
    /// @param _amount uint256 The amount of tokens to migrate.
    function acceptMigration(address _stakeOwner, uint256 _amount) external override {
        require(msg.sender == stakingContractAddress, "Unauthorized caller");
        require(_amount > 0, "Amount is 0");
        require(_stakeOwner == stakeOwner, "Stake owner is not allowed");

        token.safeTransferFrom(msg.sender, address(this), _amount);

        _syncDelegations(_stakeOwner);

        emit AcceptedMigration(_stakeOwner, _amount, token.balanceOf(address(this)));
    }

    /// @dev Syncs the Delegations contract's record of the stake owner with the staking contract.
    /// The staking contract has already deducted the migrated amount before calling acceptMigration, but the
    /// Delegations contract ignores the staking contract's migration notification (its stakeMigration is a no-op).
    /// Without this sync, the migrated stake would keep counting towards the owner's guardian (voting power,
    /// committee weight) and keep accruing staking rewards. If the sync fails, the whole migration reverts.
    function _syncDelegations(address _stakeOwner) private {
        address delegationsAddress = contractRegistry.getContract("delegations");
        require(delegationsAddress != address(0), "Delegations contract not found");
        IDelegations delegations = IDelegations(delegationsAddress);

        delegations.refreshStake(_stakeOwner);

        (, uint256 recordedStake) = delegations.getDelegationInfo(_stakeOwner);
        require(
            recordedStake == IStakingContract(stakingContractAddress).getStakeBalanceOf(_stakeOwner),
            "Delegations out of sync"
        );
    }

    /// @dev Sends the migrated tokens to staker's destination address.
    /// Anyone can call this function. It will only send the tokens if cooldown has finished.
    function recoverTokens() external {
        uint256 tokensBalance = token.balanceOf(address(this));
        require(tokensBalance > 0, "No tokens to recover");
        require(block.timestamp > cooldownExpiry, "Cooldown");
        token.safeTransfer(destAddress, tokensBalance);

        emit TokensRecovered(stakeOwner, destAddress, tokensBalance);
    }

    /// @dev Returns the address of the underlying staked token.
    /// @return IERC20 The address of the token.
    function getToken() external view override returns (IERC20) {
        return token;
    }
}
