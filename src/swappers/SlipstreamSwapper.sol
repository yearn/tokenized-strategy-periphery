// SPDX-License-Identifier: AGPL-3.0
pragma solidity >=0.8.18;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {ISlipstreamSwapRouter} from "../interfaces/Slipstream/ISwapRouter.sol";
import {BaseSwapper} from "./BaseSwapper.sol";

/**
 * @title SlipstreamSwapper
 * @notice Inherit this helper to swap through Aerodrome Slipstream CL pools.
 * @dev Defaults to Base's WETH and Slipstream router. The inheriting strategy may
 *      configure both addresses and must set a tick spacing for every pool it uses.
 *      A configured direct pool takes priority; otherwise swaps route through base.
 *      The inheriting strategy must expose permissioned configuration and supply
 *      meaningful minAmountOut or maxAmountIn bounds.
 */
contract SlipstreamSwapper is BaseSwapper {
    using SafeERC20 for ERC20;

    error InvalidTickSpacing();
    error MissingTickSpacing(address tokenIn, address tokenOut);

    address public base = 0x4200000000000000000000000000000000000006; // WETH on Base
    address public router = 0x9Ee35Bf1bd69a03c6F0393582030fCe8Bb93D418; // Slipstream router on Base

    mapping(address => mapping(address => int24)) public tickSpacing;

    function _setTickSpacing(address _token0, address _token1, int24 _tickSpacing) internal virtual {
        if (_tickSpacing < 0) revert InvalidTickSpacing();
        tickSpacing[_token0][_token1] = _tickSpacing;
        tickSpacing[_token1][_token0] = _tickSpacing;
    }

    function _swapFrom(address _from, address _to, uint256 _amountIn, uint256 _minAmountOut)
        internal
        virtual
        returns (uint256 _amountOut)
    {
        if (_amountIn == 0 || _amountIn < minAmountToSell[_from]) return 0;

        int24 directSpacing = tickSpacing[_from][_to];
        bytes memory path;
        if (directSpacing == 0) {
            path = abi.encodePacked(_from, _spacing(_from, base), base, _spacing(base, _to), _to);
        }

        _checkAllowance(router, _from, _amountIn);

        if (directSpacing != 0) {
            _amountOut = ISlipstreamSwapRouter(router)
                .exactInputSingle(
                    ISlipstreamSwapRouter.ExactInputSingleParams(
                        _from, _to, directSpacing, address(this), block.timestamp, _amountIn, _minAmountOut, 0
                    )
                );
        } else {
            _amountOut = ISlipstreamSwapRouter(router)
                .exactInput(
                    ISlipstreamSwapRouter.ExactInputParams(
                        path, address(this), block.timestamp, _amountIn, _minAmountOut
                    )
                );
        }
    }

    function _swapTo(address _from, address _to, uint256 _amountTo, uint256 _maxAmountFrom)
        internal
        virtual
        returns (uint256 _amountIn)
    {
        if (_amountTo == 0 || _maxAmountFrom == 0 || _maxAmountFrom < minAmountToSell[_from]) return 0;

        int24 directSpacing = tickSpacing[_from][_to];
        bytes memory path;
        if (directSpacing == 0) {
            // Slipstream exact-output paths run from the output token back to the input token.
            path = abi.encodePacked(_to, _spacing(base, _to), base, _spacing(_from, base), _from);
        }

        _checkAllowance(router, _from, _maxAmountFrom);

        if (directSpacing != 0) {
            _amountIn = ISlipstreamSwapRouter(router)
                .exactOutputSingle(
                    ISlipstreamSwapRouter.ExactOutputSingleParams(
                        _from, _to, directSpacing, address(this), block.timestamp, _amountTo, _maxAmountFrom, 0
                    )
                );
        } else {
            _amountIn = ISlipstreamSwapRouter(router)
                .exactOutput(
                    ISlipstreamSwapRouter.ExactOutputParams(
                        path, address(this), block.timestamp, _amountTo, _maxAmountFrom
                    )
                );
        }
    }

    function _spacing(address _token0, address _token1) internal view returns (int24 spacing) {
        spacing = tickSpacing[_token0][_token1];
        if (spacing == 0) revert MissingTickSpacing(_token0, _token1);
    }

    function _checkAllowance(address _spender, address _token, uint256 _amount) internal virtual {
        if (ERC20(_token).allowance(address(this), _spender) < _amount) {
            ERC20(_token).forceApprove(_spender, _amount);
        }
    }
}
