// SPDX-License-Identifier: AGPL-3.0
pragma solidity >=0.8.18;

import {IBaseSwapper} from "./IBaseSwapper.sol";

interface ISlipstreamSwapper is IBaseSwapper {
    function base() external view returns (address);
    function router() external view returns (address);
    function tickSpacing(address, address) external view returns (int24);
}
