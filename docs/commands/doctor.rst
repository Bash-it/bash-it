.. _doctor:

Bash-it doctor
^^^^^^^^^^^^^^

Run this command to check your Bash-it configuration.

.. code-block:: bash

   bash-it doctor

This is the same as ``bash-it doctor summary``. The report shows your environment,
Bash-it version, startup configuration and enabled components. It also checks
for updates and may prompt you to update. Review the report before sharing it,
as it can include lines from your shell configuration files.

Choose a log level to reload your Bash initialization file and see log messages.

.. code-block:: bash

   bash-it doctor errors     # Errors only
   bash-it doctor warnings   # Errors and warnings
   bash-it doctor all        # Errors, warnings and debug messages
