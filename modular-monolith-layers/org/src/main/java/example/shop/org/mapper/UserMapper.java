package example.shop.org.mapper;

/** Stands in for a MyBatis mapper: the only layer that touches the database. */
public class UserMapper {
    public String selectName(int id) {
        return "user " + id;
    }
}
