// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;
import {SpendPermissionManager} from "../../../src/SpendPermissionManager.sol";
import {SpendPermissionManagerBase} from "../../base/SpendPermissionManagerBase.sol";
contract CallbackToken {
 SpendPermissionManager public manager;
 SpendPermissionManager.SpendPermission private permission;
 mapping(address => uint256) public balanceOf;
 mapping(address => mapping(address => uint256)) public allowance;
 bool private entered;
 bool public nestedSucceeded;
 bool public callbackAttempted;
 constructor(SpendPermissionManager manager_) { manager = manager_; }
 function mint(address to, uint256 amount) external { balanceOf[to] += amount; }
 function approve(address spender, uint256 amount) external returns (bool) { allowance[msg.sender][spender] = amount; return true; }
 function transferFrom(address from, address to, uint256 amount) external returns (bool) {
  require(allowance[from][msg.sender] >= amount, "allowance"); require(balanceOf[from] >= amount, "balance");
  if (!entered) { entered = true; callbackAttempted = true; try manager.spend(permission, 60) { nestedSucceeded = true; } catch { nestedSucceeded = false; } }
  allowance[from][msg.sender] -= amount; balanceOf[from] -= amount; balanceOf[to] += amount; return true;
 }
 function start(SpendPermissionManager.SpendPermission calldata p) external { permission = p; manager.spend(p, 60); }
}
contract CoinbaseReentrantTokenTest is SpendPermissionManagerBase {
 function setUp() public { _initializeSpendPermissionManager(); vm.prank(owner); account.addOwnerAddress(address(mockSpendPermissionManager)); }
 function test_tokenCallbackCannotExceedAllowance() public {
  CallbackToken token = new CallbackToken(mockSpendPermissionManager);
  SpendPermissionManager.SpendPermission memory p = SpendPermissionManager.SpendPermission({account: address(account), spender: address(token), token: address(token), start: 1, end: 1000, period: 100, allowance: 100, salt: 1, extraData: hex""});
  token.mint(address(account), 200); vm.prank(address(account)); mockSpendPermissionManager.approve(p); vm.warp(2); token.start(p);
  assertTrue(token.callbackAttempted(), "callback did not execute"); assertFalse(token.nestedSucceeded(), "nested spend exceeded allowance"); assertEq(token.balanceOf(address(account)), 140); assertEq(token.balanceOf(address(token)), 60);
  SpendPermissionManager.PeriodSpend memory usage = mockSpendPermissionManager.getCurrentPeriod(p); assertEq(usage.spend, 60);
 }
}
