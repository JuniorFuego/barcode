// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title IERC721Mintable
 * @dev Interface for ERC721 contracts that support minting by authorized controllers
 */
interface IERC721Mintable {
    /**
     * @dev Mints a new token to the specified address
     * @param to The address to mint the token to
     */
    function mint(address to) external;
}