// SPDX-License-Identifier: AGPL-3.0
pragma solidity >=0.8.18;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ISlipstreamSwapRouter} from "../interfaces/Slipstream/ISwapRouter.sol";
import {SlipstreamSwapper} from "../swappers/SlipstreamSwapper.sol";

contract SlipstreamTestToken is ERC20 {
    constructor(string memory name_) ERC20(name_, name_) {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract SlipstreamSwapperHarness is SlipstreamSwapper {
    function setRouter(address value) external {
        router = value;
    }

    function setBase(address value) external {
        base = value;
    }

    function setTickSpacing(address a, address b, int24 value) external {
        _setTickSpacing(a, b, value);
    }

    function setMinAmountToSell(address token, uint256 amount) external {
        _setMinAmountToSell(token, amount);
    }

    function swapFrom(address a, address b, uint256 amountIn, uint256 minOut) external returns (uint256) {
        return _swapFrom(a, b, amountIn, minOut);
    }

    function swapTo(address a, address b, uint256 amountOut, uint256 maxIn) external returns (uint256) {
        return _swapTo(a, b, amountOut, maxIn);
    }
}

contract SlipstreamSwapperTest is Test {
    SlipstreamSwapperHarness swapper;
    SlipstreamTestToken vvv;
    SlipstreamTestToken usdc;
    SlipstreamTestToken weth;
    address constant ROUTER = address(0xBEEF);

    function setUp() public {
        swapper = new SlipstreamSwapperHarness();
        vvv = new SlipstreamTestToken("VVV");
        usdc = new SlipstreamTestToken("USDC");
        weth = new SlipstreamTestToken("WETH");
        swapper.setRouter(ROUTER);
        swapper.setBase(address(weth));
        vvv.mint(address(swapper), 1000);
        swapper.setTickSpacing(address(vvv), address(usdc), 50);
    }

    function testDirectExactInputUsesTickSpacingAndMinOut() public {
        ISlipstreamSwapRouter.ExactInputSingleParams memory params = ISlipstreamSwapRouter.ExactInputSingleParams(
            address(vvv), address(usdc), 50, address(swapper), block.timestamp, 100, 80, 0
        );
        bytes memory data = abi.encodeCall(ISlipstreamSwapRouter.exactInputSingle, (params));
        vm.mockCall(ROUTER, data, abi.encode(uint256(90)));
        vm.expectCall(ROUTER, data);

        assertEq(swapper.swapFrom(address(vvv), address(usdc), 100, 80), 90);
        assertEq(vvv.allowance(address(swapper), ROUTER), 100);
    }

    function testDirectExactOutputUsesTickSpacingAndMaxIn() public {
        ISlipstreamSwapRouter.ExactOutputSingleParams memory params = ISlipstreamSwapRouter.ExactOutputSingleParams(
            address(vvv), address(usdc), 50, address(swapper), block.timestamp, 80, 100, 0
        );
        bytes memory data = abi.encodeCall(ISlipstreamSwapRouter.exactOutputSingle, (params));
        vm.mockCall(ROUTER, data, abi.encode(uint256(95)));
        vm.expectCall(ROUTER, data);

        assertEq(swapper.swapTo(address(vvv), address(usdc), 80, 100), 95);
        assertEq(vvv.allowance(address(swapper), ROUTER), 100);
    }

    function testTwoHopExactInputPath() public {
        swapper.setTickSpacing(address(vvv), address(usdc), 0);
        swapper.setTickSpacing(address(vvv), address(weth), 100);
        swapper.setTickSpacing(address(weth), address(usdc), 1);
        bytes memory path = abi.encodePacked(address(vvv), int24(100), address(weth), int24(1), address(usdc));
        ISlipstreamSwapRouter.ExactInputParams memory params =
            ISlipstreamSwapRouter.ExactInputParams(path, address(swapper), block.timestamp, 100, 80);
        bytes memory data = abi.encodeCall(ISlipstreamSwapRouter.exactInput, (params));
        vm.mockCall(ROUTER, data, abi.encode(uint256(90)));
        vm.expectCall(ROUTER, data);

        assertEq(swapper.swapFrom(address(vvv), address(usdc), 100, 80), 90);
    }

    function testTwoHopExactOutputPathIsReversed() public {
        swapper.setTickSpacing(address(vvv), address(usdc), 0);
        swapper.setTickSpacing(address(vvv), address(weth), 100);
        swapper.setTickSpacing(address(weth), address(usdc), 1);
        bytes memory path = abi.encodePacked(address(usdc), int24(1), address(weth), int24(100), address(vvv));
        ISlipstreamSwapRouter.ExactOutputParams memory params =
            ISlipstreamSwapRouter.ExactOutputParams(path, address(swapper), block.timestamp, 80, 100);
        bytes memory data = abi.encodeCall(ISlipstreamSwapRouter.exactOutput, (params));
        vm.mockCall(ROUTER, data, abi.encode(uint256(95)));
        vm.expectCall(ROUTER, data);

        assertEq(swapper.swapTo(address(vvv), address(usdc), 80, 100), 95);
    }

    function testMissingHopRevertsBeforeApproval() public {
        swapper.setTickSpacing(address(vvv), address(usdc), 0);
        swapper.setTickSpacing(address(vvv), address(weth), 100);
        vm.expectRevert(
            abi.encodeWithSelector(SlipstreamSwapper.MissingTickSpacing.selector, address(weth), address(usdc))
        );
        swapper.swapFrom(address(vvv), address(usdc), 100, 80);
        assertEq(vvv.allowance(address(swapper), ROUTER), 0);
    }

    function testMinimumAmountSkipsSwap() public {
        swapper.setMinAmountToSell(address(vvv), 101);
        assertEq(swapper.swapFrom(address(vvv), address(usdc), 100, 80), 0);
        assertEq(swapper.swapTo(address(vvv), address(usdc), 80, 100), 0);
        assertEq(vvv.allowance(address(swapper), ROUTER), 0);
    }

    function testNegativeTickSpacingReverts() public {
        vm.expectRevert(SlipstreamSwapper.InvalidTickSpacing.selector);
        swapper.setTickSpacing(address(vvv), address(usdc), -1);
    }
}
