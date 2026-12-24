// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import {SpendPermissionManager} from "../../../src/SpendPermissionManager.sol";
import {SpendPermissionManagerBase} from "../../base/SpendPermissionManagerBase.sol";

/// @notice Isolated permission boundary tests for SpendPermissionManager.
///         Verifies that an approved permission cannot spend outside its
///         valid time window or after revocation, and that unauthorized
///         spenders are rejected.
contract CoinbasePermissionBoundaryTest is SpendPermissionManagerBase {

    function setUp() public {
        _initializeSpendPermissionManager();
        vm.prank(owner);
        account.addOwnerAddress(address(mockSpendPermissionManager));
    }

    // ------------------------------------------------------------------
    // Helper: build a native-token permission with explicit time bounds
    // ------------------------------------------------------------------
    function _buildPermission(
        address _spender,
        uint48 _start,
        uint48 _end,
        uint160 _allowance
    ) internal view returns (SpendPermissionManager.SpendPermission memory) {
        return SpendPermissionManager.SpendPermission({
            account: address(account),
            spender: _spender,
            token: NATIVE_TOKEN,
            start: _start,
            end: _end,
            period: _end - _start,
            allowance: _allowance,
            salt: 0,
            extraData: hex""
        });
    }

    // ------------------------------------------------------------------
    // Test 1: Cannot spend before the permission start time
    // ------------------------------------------------------------------
    function test_cannotSpendBeforeStart() public {
        uint48 start = uint48(block.timestamp + 100);
        uint48 end = start + 604800;
        uint160 amt = 1 ether;

        SpendPermissionManager.SpendPermission memory p =
            _buildPermission(spender, start, end, amt);

        vm.deal(address(account), amt);

        // Approve via direct call from the account
        vm.prank(address(account));
        mockSpendPermissionManager.approve(p);
        assertTrue(mockSpendPermissionManager.isValid(p));

        // Attempt to spend before start – must revert
        vm.warp(block.timestamp); // still before start
        vm.prank(spender);
        vm.expectRevert();
        mockSpendPermissionManager.spend(p, amt);
    }

    // ------------------------------------------------------------------
    // Test 2: Cannot spend at or after the permission end time
    // ------------------------------------------------------------------
    function test_cannotSpendAtEnd() public {
        uint48 start = uint48(block.timestamp);
        uint48 end = start + 604800;
        uint160 amt = 1 ether;

        SpendPermissionManager.SpendPermission memory p =
            _buildPermission(spender, start, end, amt);

        vm.deal(address(account), amt);

        vm.prank(address(account));
        mockSpendPermissionManager.approve(p);
        assertTrue(mockSpendPermissionManager.isValid(p));

        // Warp to the exact end timestamp – must revert
        vm.warp(end);
        vm.prank(spender);
        vm.expectRevert();
        mockSpendPermissionManager.spend(p, amt);
    }

    // ------------------------------------------------------------------
    // Test 3: Cannot spend after revocation
    // ------------------------------------------------------------------
    function test_cannotSpendAfterRevocation() public {
        uint48 start = uint48(block.timestamp);
        uint48 end = start + 604800;
        uint160 amt = 1 ether;

        SpendPermissionManager.SpendPermission memory p =
            _buildPermission(spender, start, end, amt);

        vm.deal(address(account), amt);

        // Approve
        vm.prank(address(account));
        mockSpendPermissionManager.approve(p);
        assertTrue(mockSpendPermissionManager.isValid(p));

        // Revoke
        vm.prank(address(account));
        mockSpendPermissionManager.revoke(p);
        assertFalse(mockSpendPermissionManager.isValid(p));

        // Attempt to spend after revocation – must revert
        vm.prank(spender);
        vm.expectRevert();
        mockSpendPermissionManager.spend(p, amt);
    }

    // ------------------------------------------------------------------
    // Test 4: An unauthorized spender (different address) cannot spend
    // ------------------------------------------------------------------
    function test_unauthorizedSpenderCannotSpend() public {
        uint48 start = uint48(block.timestamp);
        uint48 end = start + 604800;
        uint160 amt = 1 ether;

        // Permission is approved for `spender` only
        SpendPermissionManager.SpendPermission memory p =
            _buildPermission(spender, start, end, amt);

        vm.deal(address(account), amt);

        vm.prank(address(account));
        mockSpendPermissionManager.approve(p);
        assertTrue(mockSpendPermissionManager.isValid(p));

        // A completely different address tries to spend using this permission
        address unauthorized = address(0xBEEF);
        vm.prank(unauthorized);
        vm.expectRevert();
        mockSpendPermissionManager.spend(p, amt);
    }
}
