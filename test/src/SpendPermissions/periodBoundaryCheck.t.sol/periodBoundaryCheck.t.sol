// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import {SpendPermissionManager} from "../../../src/SpendPermissionManager.sol";
import {SpendPermissionManagerBase} from "../../base/SpendPermissionManagerBase.sol";

contract CoinbasePeriodBoundaryTest is SpendPermissionManagerBase {
    function setUp() public {
        _initializeSpendPermissionManager();
        vm.prank(owner);
        account.addOwnerAddress(address(mockSpendPermissionManager));
    }

    function test_periodBoundaryResetsOnlyAtExactBoundary() public {
        SpendPermissionManager.SpendPermission memory p = SpendPermissionManager.SpendPermission({
            account: address(account),
            spender: address(this),
            token: mockSpendPermissionManager.NATIVE_TOKEN(),
            allowance: 100,
            start: 10,
            end: 310,
            period: 100,
            salt: 77,
            extraData: hex""
        });

        vm.prank(address(account));
        mockSpendPermissionManager.approve(p);

        vm.warp(109);
        assertEq(mockSpendPermissionManager.getCurrentPeriod(p).start, 10);

        vm.warp(110);
        assertEq(mockSpendPermissionManager.getCurrentPeriod(p).start, 110);

        vm.warp(209);
        assertEq(mockSpendPermissionManager.getCurrentPeriod(p).start, 110);

        vm.warp(210);
        assertEq(mockSpendPermissionManager.getCurrentPeriod(p).start, 210);

        vm.warp(310);
        vm.expectRevert();
        mockSpendPermissionManager.getCurrentPeriod(p);
    }
}
