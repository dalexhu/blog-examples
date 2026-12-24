package example.shop.org.service;

import example.shop.org.mapper.UserMapper;

public class UserService {
    private final UserMapper users = new UserMapper();

    public String nameOf(int id) {
        return users.selectName(id);
    }
}
