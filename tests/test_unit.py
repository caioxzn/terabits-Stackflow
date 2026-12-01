
from app.services import application_exists


def test_application_exists():
    applications = [
        {"name": "sistema-exemplo", "repository": "https://github.com/exemplo/sistema"}
    ]

    result = application_exists(applications, "sistema-exemplo")

    assert result is True


def test_application_does_not_exist():
    applications = [
        {"name": "sistema-exemplo", "repository": "https://github.com/exemplo/sistema"}
    ]

    result = application_exists(applications, "outro-sistema")

    assert result is False


def test_application_exists_with_empty_list():
    result = application_exists([], "sistema-exemplo")

    assert result is False
