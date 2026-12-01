def application_exists(applications, name):
    return any(
        app["name"] == name
        for app in applications
    )