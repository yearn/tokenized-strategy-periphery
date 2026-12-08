// SPDX-License-Identifier: AGPL-3.0
pragma solidity >=0.8.18;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SlipstreamSwapperHarness} from "./SlipstreamSwapper.t.sol";

/// @dev Run with BASE_RPC_URL set to a Base archive RPC endpoint.
contract SlipstreamSwapperBaseForkTest is Test {
    address constant VVV = 0xacfE6019Ed1A7Dc6f7B508C02d1b04ec88cC21bf;
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    uint256 constant BASE_BLOCK = 67_709_465;

    SlipstreamSwapperHarness swapper;

    function setUp() public {
        string memory rpc = vm.envOr("BASE_RPC_URL", string(""));
        if (bytes(rpc).length == 0) return;

        vm.createSelectFork(rpc, BASE_BLOCK);
        swapper = new SlipstreamSwapperHarness();
        swapper.setTickSpacing(VVV, USDC, 50);
    }

    function testDirectExactInputOnBase() public {
        if (address(swapper) == address(0)) return;

        uint256 amountIn = 1e18;
        deal(VVV, address(swapper), amountIn);

        uint256 amountOut = swapper.swapFrom(VVV, USDC, amountIn, 1);

        assertGt(amountOut, 0);
        assertEq(ERC20(VVV).balanceOf(address(swapper)), 0);
        assertEq(ERC20(USDC).balanceOf(address(swapper)), amountOut);
    }

    function testDirectExactOutputOnBase() public {
        if (address(swapper) == address(0)) return;

        uint256 maxAmountIn = 100e18;
        uint256 amountOut = 10_000; // 0.01 USDC
        deal(VVV, address(swapper), maxAmountIn);

        uint256 amountIn = swapper.swapTo(VVV, USDC, amountOut, maxAmountIn);

        assertGt(amountIn, 0);
        assertLe(amountIn, maxAmountIn);
        assertEq(ERC20(VVV).balanceOf(address(swapper)), maxAmountIn - amountIn);
        assertEq(ERC20(USDC).balanceOf(address(swapper)), amountOut);
    }
}
